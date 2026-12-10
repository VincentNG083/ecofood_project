import json
import os
from datetime import datetime, timedelta, timezone
from typing import List, Optional

from fastapi import Depends, FastAPI, File, HTTPException, Query, Response, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy import func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

import crud
import migrations
import models
import schemas
from ai_vision import analyze_food_image
from database import engine, get_db

models.Base.metadata.create_all(bind=engine)
migrations.upgrade_legacy_schema(engine)

app = FastAPI(title="ECOFOOD API", version="2.2.0")

# Phục vụ ảnh minh họa lưu cục bộ trong thư mục backend/static/images/
os.makedirs("static/images", exist_ok=True)
app.mount("/static", StaticFiles(directory="static"), name="static")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
def health_check():
    return {"status": "ok", "app": "ECOFOOD", "version": "2.2.0"}


@app.post("/foods/", response_model=schemas.FoodResponse, status_code=201)
def create_food(food_in: schemas.FoodCreate, db: Session = Depends(get_db)):
    return crud.create_food_with_methods(db=db, food_in=food_in)


@app.get("/foods/", response_model=List[schemas.FoodResponse])
def list_foods(
    q: Optional[str] = Query(default=None, description="Từ khóa tìm theo tên hoặc alias"),
    category: Optional[str] = Query(default=None, description="Lọc theo danh mục thực phẩm"),
    db: Session = Depends(get_db),
):
    return crud.search_foods(db=db, query=q, category=category)


@app.get("/foods/{food_id}", response_model=schemas.FoodResponse)
def get_food(food_id: int, db: Session = Depends(get_db)):
    food = crud.get_food_by_id(db=db, food_id=food_id)
    if not food:
        raise HTTPException(status_code=404, detail="Không tìm thấy thực phẩm")
    return food


XP_PER_COMPLETION = 5


def _total_xp(db: Session, device_id: str) -> int:
    total = (
        db.query(func.coalesce(func.sum(models.TaskCompletion.xp_awarded), 0))
        .filter(models.TaskCompletion.device_id == device_id)
        .scalar()
    )
    stored_items_xp = (
        db.query(func.count(models.StoredItem.id))
        .filter(
            models.StoredItem.device_id == device_id,
            models.StoredItem.xp_awarded.is_(True),
        )
        .scalar()
    )
    return int(total or 0) + int(stored_items_xp or 0) * XP_PER_COMPLETION


@app.post(
    "/storage/items",
    response_model=schemas.StoredItemCreateResponse,
    status_code=201,
)
def create_storage_item(
    request: schemas.StoredItemCreate,
    response: Response,
    db: Session = Depends(get_db),
):
    food = crud.get_food_by_id(db, request.food_id)
    if food is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy thực phẩm")

    method = (
        db.query(models.PreservationMethod)
        .filter(
            models.PreservationMethod.id == request.method_id,
            models.PreservationMethod.food_id == request.food_id,
        )
        .first()
    )
    if method is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy phương pháp")

    condition = request.initial_condition or "fresh"
    if condition == "overnight_out":
        response.status_code = 200
        return schemas.StoredItemCreateResponse(
            requires_sensory_check=True,
            spoilage_signs=json.loads(food.spoilage_signs_json or "[]"),
        )

    now = datetime.now(timezone.utc)
    estimated_expiry = crud.calculate_dynamic_expiry(
        method,
        condition,
        request.package_expiry,
        now,
    )
    priority_alert = crud.storage_priority_alert(condition)
    if estimated_expiry <= now:
        status = "expired"
    elif priority_alert or estimated_expiry <= now + timedelta(hours=24):
        status = "use_soon"
    else:
        status = "safe"

    item = models.StoredItem(
        device_id=request.device_id,
        food_id=request.food_id,
        method_id=request.method_id,
        initial_condition=condition,
        package_expiry=request.package_expiry,
        stored_at=now,
        estimated_expiry=estimated_expiry,
        status=status,
        priority_alert=priority_alert,
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return schemas.StoredItemCreateResponse(
        requires_sensory_check=False,
        item=crud.storage_item_response(item),
    )


@app.post(
    "/storage/items/sensory-check",
    response_model=schemas.SensoryCheckResponse,
)
def check_food_sensory_signs(
    request: schemas.SensoryCheckRequest,
    db: Session = Depends(get_db),
):
    food = crud.get_food_by_id(db, request.food_id)
    if food is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy thực phẩm")

    spoilage_signs = json.loads(food.spoilage_signs_json or "[]")
    if set(request.answers) != set(spoilage_signs):
        raise HTTPException(
            status_code=422,
            detail="Cần trả lời Có/Không cho toàn bộ dấu hiệu được cung cấp",
        )

    has_spoilage_signs = any(request.answers.values())
    should_discard = (
        has_spoilage_signs or request.initial_condition == "overnight_out"
    )
    if should_discard:
        message = (
            "Cảnh báo loại bỏ thực phẩm để tránh nguy cơ ngộ độc."
            if has_spoilage_signs
            else (
                "Không thấy dấu hiệu hư hỏng rõ ràng, nhưng cảm quan không thể "
                "xác nhận an toàn sau khi để ngoài qua đêm. Khuyến nghị loại bỏ."
            )
        )
    else:
        message = (
            "Không thấy dấu hiệu hư hỏng rõ ràng. Hãy chế biến chín kỹ ngay "
            "trong hôm nay."
        )

    return schemas.SensoryCheckResponse(
        action="discard" if should_discard else "cook_today",
        has_spoilage_signs=has_spoilage_signs,
        message=message,
    )


@app.get(
    "/storage/items",
    response_model=List[schemas.StoredItemResponse],
)
def get_storage_items(
    device_id: str = Query(min_length=16, max_length=64),
    db: Session = Depends(get_db),
):
    items = crud.list_storage_items(db, device_id)
    return [crud.storage_item_response(item) for item in items]


@app.patch(
    "/storage/items/{item_id}",
    response_model=schemas.StoredItemUpdateResponse,
)
def update_storage_item(
    item_id: int,
    request: schemas.StoredItemUpdate,
    device_id: str = Query(min_length=16, max_length=64),
    db: Session = Depends(get_db),
):
    item = (
        db.query(models.StoredItem)
        .filter(
            models.StoredItem.id == item_id,
            models.StoredItem.device_id == device_id,
        )
        .first()
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy món trong kho")

    if request.method_id is not None:
        method = (
            db.query(models.PreservationMethod)
            .filter(
                models.PreservationMethod.id == request.method_id,
                models.PreservationMethod.food_id == item.food_id,
            )
            .first()
        )
        if method is None:
            raise HTTPException(status_code=404, detail="Không tìm thấy phương pháp")
        moving_to_freezer = "ngăn đông" in method.storage_zone.lower()
        expiry = item.estimated_expiry
        if expiry.tzinfo is None:
            expiry = expiry.replace(tzinfo=timezone.utc)
        if (
            item.status in ("expired", "consumed", "discarded")
            or expiry <= datetime.now(timezone.utc)
        ):
            raise HTTPException(
                status_code=409,
                detail="Không thể đổi phương pháp cho món đã quá hạn hoặc đã kết thúc.",
            )
        if moving_to_freezer and item.initial_condition != "fresh":
            raise HTTPException(
                status_code=409,
                detail=(
                    "Chỉ cấp đông thực phẩm còn tươi và chưa quá hạn; "
                    "cấp đông không khôi phục an toàn cho thực phẩm đã để ngoài."
                ),
            )

        item.method_id = method.id
        item.estimated_expiry = crud.calculate_dynamic_expiry(
            method,
            item.initial_condition,
            item.package_expiry,
            item.stored_at,
        )
        now = datetime.now(timezone.utc)
        item.status = (
            "expired"
            if item.estimated_expiry <= now
            else (
                "use_soon"
                if item.priority_alert
                or item.estimated_expiry <= now + timedelta(hours=24)
                else "safe"
            )
        )

    xp_awarded = 0
    if request.status == "consumed":
        updated_count = (
            db.query(models.StoredItem)
            .filter(
                models.StoredItem.id == item_id,
                models.StoredItem.device_id == device_id,
                models.StoredItem.xp_awarded.is_(False),
            )
            .update(
                {
                    models.StoredItem.status: "consumed",
                    models.StoredItem.xp_awarded: True,
                },
                synchronize_session=False,
            )
        )
        if updated_count:
            xp_awarded = XP_PER_COMPLETION
        else:
            item.status = "consumed"
    elif request.status == "discarded":
        item.status = "discarded"

    db.commit()
    item = (
        db.query(models.StoredItem)
        .filter(models.StoredItem.id == item_id)
        .first()
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy món trong kho")

    return schemas.StoredItemUpdateResponse(
        item=crud.storage_item_response(item),
        xp_awarded=xp_awarded,
        total_xp=_total_xp(db, device_id),
    )


@app.get("/users/xp/{device_id}")
def get_user_xp(device_id: str, db: Session = Depends(get_db)):
    completed_count = (
        db.query(func.count(models.TaskCompletion.id))
        .filter(models.TaskCompletion.device_id == device_id)
        .scalar()
    )
    return {
        "device_id": device_id,
        "total_xp": _total_xp(db, device_id),
        "completed_tasks": int(completed_count or 0),
    }


@app.post(
    "/users/complete-task",
    response_model=schemas.TaskCompletionResponse,
)
def complete_task(
    request: schemas.TaskCompletionRequest,
    db: Session = Depends(get_db),
):
    method = (
        db.query(models.PreservationMethod)
        .filter(
            models.PreservationMethod.id == request.method_id,
            models.PreservationMethod.food_id == request.food_id,
        )
        .first()
    )
    if method is None:
        raise HTTPException(status_code=404, detail="Không tìm thấy phương pháp")

    expected_steps = {
        int(step["step_number"])
        for step in json.loads(method.steps_json or "[]")
    }
    submitted_steps = request.completed_step_numbers

    if (
        len(set(submitted_steps)) != len(submitted_steps)
        or set(submitted_steps) != expected_steps
    ):
        raise HTTPException(status_code=400, detail="Chưa hoàn thành đủ các bước")

    filters = {
        "device_id": request.device_id,
        "food_id": request.food_id,
        "method_id": request.method_id,
    }

    existing = db.query(models.TaskCompletion).filter_by(**filters).first()
    if existing:
        return schemas.TaskCompletionResponse(
            xp_awarded=0,
            total_xp=_total_xp(db, request.device_id),
            already_completed=True,
        )

    db.add(models.TaskCompletion(**filters, xp_awarded=XP_PER_COMPLETION))
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        existing = db.query(models.TaskCompletion).filter_by(**filters).first()
        if existing is None:
            raise

        return schemas.TaskCompletionResponse(
            xp_awarded=0,
            total_xp=_total_xp(db, request.device_id),
            already_completed=True,
        )

    return schemas.TaskCompletionResponse(
        xp_awarded=XP_PER_COMPLETION,
        total_xp=_total_xp(db, request.device_id),
        already_completed=False,
    )


@app.post("/detect-table")
async def detect_table_foods(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
):
    image_bytes = await file.read()
    known_foods = [f.name for f in db.query(models.Food).all()]
    try:
        items = analyze_food_image(
            image_bytes=image_bytes,
            mime_type=file.content_type or "image/jpeg",
            known_foods=known_foods,
            is_receipt=False,
        )
        return {"items": items}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Lỗi nhận diện bàn thực phẩm: {str(e)}")


@app.post("/ocr/scan")
async def scan_receipt_foods(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
):
    image_bytes = await file.read()
    known_foods = [f.name for f in db.query(models.Food).all()]
    try:
        items = analyze_food_image(
            image_bytes=image_bytes,
            mime_type=file.content_type or "image/jpeg",
            known_foods=known_foods,
            is_receipt=True,
        )
        return {"items": items}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Lỗi quét hóa đơn: {str(e)}")
