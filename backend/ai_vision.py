import logging
import os
import random
import time
from typing import List, Optional
from dotenv import load_dotenv
from pydantic import BaseModel
from google import genai
from google.genai import errors
from google.genai import types

load_dotenv()  # Tự động nạp biến GEMINI_API_KEY từ tệp backend/.env

logger = logging.getLogger(__name__)
DEFAULT_GEMINI_MODELS = (
    "gemini-4-hydrogen",
    "gemini-3.5-flash-lite",
    "gemini-3.8-flash",
)
RETRYABLE_GEMINI_STATUS_CODES = {408, 429, 500, 502, 503, 504}
MAX_ATTEMPTS_PER_MODEL = 2
MAX_RETRY_AFTER_SECONDS = 3.0


class DetectedFoodResponse(BaseModel):
    items: List[str]


class GeminiUnavailableError(RuntimeError):
    pass


class UnsupportedImageTypeError(ValueError):
    pass


def _resolve_image_mime_type(image_bytes: bytes, declared_mime_type: str) -> str:
    if not image_bytes:
        raise UnsupportedImageTypeError("Tệp ảnh rỗng hoặc không hợp lệ.")

    if image_bytes.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if image_bytes.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if image_bytes.startswith((b"GIF87a", b"GIF89a")):
        return "image/gif"
    if (
        len(image_bytes) >= 12
        and image_bytes[:4] == b"RIFF"
        and image_bytes[8:12] == b"WEBP"
    ):
        return "image/webp"

    if len(image_bytes) >= 12 and image_bytes[4:8] == b"ftyp":
        brand = image_bytes[8:12]
        if brand in {b"heic", b"heix", b"hevc", b"hevx"}:
            return "image/heic"
        if brand in {b"mif1", b"msf1"}:
            return "image/heif"
        if brand in {b"avif", b"avis"}:
            return "image/avif"

    normalized_mime_type = declared_mime_type.split(";", 1)[0].strip().lower()
    if normalized_mime_type.startswith("image/"):
        return normalized_mime_type

    raise UnsupportedImageTypeError(
        "Định dạng ảnh không được hỗ trợ. Hãy gửi ảnh JPEG, PNG, GIF, WebP, "
        "HEIC/HEIF hoặc AVIF."
    )


def _configured_gemini_models() -> List[str]:
    configured_models = os.getenv("GEMINI_MODEL_FALLBACKS")
    model_names = configured_models.split(",") if configured_models else DEFAULT_GEMINI_MODELS
    models = list(dict.fromkeys(name.strip() for name in model_names if name.strip()))
    if not models:
        raise RuntimeError("GEMINI_MODEL_FALLBACKS không chứa model nào")
    return models


def _retry_delay_seconds(error: errors.APIError, attempt: int) -> Optional[float]:
    headers = getattr(getattr(error, "response", None), "headers", {})
    retry_after = headers.get("retry-after") if headers else None
    if retry_after is not None:
        try:
            delay = max(0.0, float(retry_after))
        except (TypeError, ValueError):
            delay = None
        if delay is not None:
            return delay if delay <= MAX_RETRY_AFTER_SECONDS else None

    return min(0.5 * (2**attempt), MAX_RETRY_AFTER_SECONDS) + random.uniform(
        0.0, 0.25
    )


def _generate_content_with_fallback(client, contents, config):
    last_error = None
    for model in _configured_gemini_models():
        for attempt in range(MAX_ATTEMPTS_PER_MODEL):
            try:
                response = client.models.generate_content(
                    model=model,
                    contents=contents,
                    config=config,
                )
                logger.info("Gemini image analysis succeeded with model %s", model)
                return response
            except errors.APIError as error:
                if error.code not in RETRYABLE_GEMINI_STATUS_CODES:
                    raise

                last_error = error
                logger.warning(
                    "Gemini model %s returned HTTP %s on attempt %s/%s",
                    model,
                    error.code,
                    attempt + 1,
                    MAX_ATTEMPTS_PER_MODEL,
                )
                if attempt + 1 < MAX_ATTEMPTS_PER_MODEL:
                    delay = _retry_delay_seconds(error, attempt)
                    if delay is not None:
                        time.sleep(delay)

    raise GeminiUnavailableError(
        "Dịch vụ nhận diện đang quá tải hoặc đã chạm giới hạn. Vui lòng thử lại sau."
    ) from last_error


def analyze_food_image(
    image_bytes: bytes,
    mime_type: str,
    known_foods: List[str],
    is_receipt: bool = False,
) -> List[str]:
    resolved_mime_type = _resolve_image_mime_type(image_bytes, mime_type)
    api_key = os.getenv("GEMINI_API_KEY")
    if not api_key:
        raise RuntimeError("Server chưa cấu hình biến môi trường GEMINI_API_KEY")

    client = genai.Client(api_key=api_key)
    known_str = ", ".join(known_foods) if known_foods else "Chưa có dữ liệu"

    if is_receipt:
        prompt = (
            "Đây là ảnh chụp hóa đơn mua hàng. Hãy đọc toàn bộ chữ trên hóa đơn và "
            "lọc ra CHỈ CÁC MẶT HÀNG LÀ THỰC PHẨM TƯƠI SỐNG HOẶC NGUYÊN LIỆU NẤU ĂN "
            "(bỏ qua túi nilon, gia vị đóng chai, đồ gia dụng, số lượng và giá tiền). "
            f"Nếu tên thực phẩm gần nghĩa với danh sách sau thì bắt buộc dùng đúng tên trong danh sách: [{known_str}]. "
            "Nếu chưa có trong danh sách, trả về tên tiếng Việt ngắn gọn, chuẩn xác."
        )
    else:
        prompt = (
            "Đây là ảnh chụp bàn hoặc rổ chứa các loại thực phẩm cần bảo quản. "
            "Hãy quan sát kỹ toàn bộ khung hình và liệt kê tất cả thực phẩm nhận diện được. "
            f"Nếu thực phẩm nhìn thấy khớp với danh sách sau thì bắt buộc dùng đúng tên trong danh sách: [{known_str}]. "
            "Nếu chưa có trong danh sách, đặt tên tiếng Việt phổ biến, ngắn gọn (VD: 'Thịt ba chỉ heo', 'Rau muống')."
        )

    response = _generate_content_with_fallback(
        client=client,
        contents=[
            types.Part.from_bytes(
                data=image_bytes,
                mime_type=resolved_mime_type,
            ),
            prompt,
        ],
        config=types.GenerateContentConfig(
            response_mime_type="application/json",
            response_schema=DetectedFoodResponse,
            temperature=0.1,
        ),
    )

    if response.parsed:
        return response.parsed.items
    return []
