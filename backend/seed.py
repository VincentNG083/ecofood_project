import json

from sqlalchemy.orm import Session

import crud
import migrations
import models
import schemas
from database import SessionLocal, engine

FOODKEEPER_REFERENCE = (
    "USDA FoodKeeper (tham khảo; thời hạn là ước tính do ECOFOOD biên soạn): "
    "https://www.foodsafety.gov/keep-food-safe/foodkeeper-app"
)

REAL_FOOD_DATA = [
    schemas.FoodCreate(
        name="Thịt ba chỉ heo",
        aliases="thịt ba rọi, thịt lợn, pork belly",
        category="Thịt cá",
        thumbnail_url="https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=500",
        overnight_out_policy="discard",
        spoilage_signs=[
            "Bề mặt nhớt hoặc dính bất thường",
            "Rỉ dịch đục",
            "Mùi chua hoặc mùi lạ",
            "Màu xám tái hoặc xanh bất thường",
        ],
        methods=[
            schemas.PreservationMethodCreate(
                method_label="Ngăn mát (ngắn ngày)",
                storage_zone="Ngăn mát (0°C - 4°C)",
                shelf_life_text="1 - 2 ngày",
                min_hours=24,
                max_hours=48,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=True,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Dùng khăn giấy sạch thấm khô hoàn toàn nước và máu thừa trên bề mặt miếng thịt "
                            "(không rửa lại bằng nước lã nếu chưa nấu ngay)."
                        ),
                        why_note="Nước và máu thừa tạo môi trường ẩm, làm vi khuẩn phát triển nhanh hơn.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/pork/cool/pork_step1.webp"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="khăn giấy sạch",
                                alternatives=[
                                    "khăn vải xô sạch vắt kiệt nước",
                                    "để thịt trên rổ thưa cho ráo tự nhiên 5–10 phút",
                                ],
                            ),
                        ],
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Quấn kín miếng thịt bằng 2 lớp màng bọc thực phẩm hoặc đặt vào hộp thủy tinh "
                            "có nắp đậy kín khí."
                        ),
                        why_note="Bao kín hạn chế oxy, hút ẩm và ngăn nhiễm khuẩn chéo trong tủ lạnh.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/pork/cool/pork_step2.webp"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="màng bọc thực phẩm",
                                alternatives=[
                                    "túi zip khóa kéo ép hết khí",
                                    "túi nilon sạch buộc chặt miệng",
                                ],
                            ),
                            schemas.MaterialSubstitute(
                                material="hộp thủy tinh",
                                alternatives=[
                                    "hộp nhựa thực phẩm PP5 có gioăng kín",
                                    "bát sứ bọc kín miệng bằng túi nilon và dây thun",
                                ],
                            ),
                        ],
                    ),
                    schemas.PreservationStep(
                        step_number=3,
                        instruction=(
                            "Đặt ở ngăn dưới cùng của ngăn mát (nơi có nhiệt độ lạnh sâu nhất) "
                            "và tách riêng khỏi rau ăn sống."
                        ),
                        why_note="Ngăn dưới cùng tránh nước thịt rơi xuống rau và mức nhiệt thường ổn định.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/pork/cool/pork_step3.webp"
                        ),
                    ),
                ],
            ),
            schemas.PreservationMethodCreate(
                method_label="Ngăn đông (dài ngày)",
                storage_zone="Ngăn đông (-18°C)",
                shelf_life_text="30 - 45 ngày",
                min_hours=720,
                max_hours=1080,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=False,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Cắt thịt thành từng phần vừa đủ cho 1 bữa ăn để tránh phải rã đông "
                            "nhiều lần làm mất chất."
                        ),
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/pork/freeze/step1.webp"
                        ),
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Bọc kín từng phần bằng màng bọc thực phẩm, cho vào túi zip ép hết không khí ra ngoài "
                            "và ghi chú ngày cấp đông."
                        ),
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/pork/freeze/step2.webp"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="màng bọc thực phẩm",
                                alternatives=[
                                    "giấy nến gấp kín mép",
                                    "túi nilon sạch quấn chặt từng phần",
                                ],
                            ),
                            schemas.MaterialSubstitute(
                                material="túi zip",
                                alternatives=[
                                    "túi nilon loại dày (dùng ống hút hút bớt khí trước khi buộc)",
                                    "hộp nhựa chịu lạnh có nắp kín",
                                ],
                            ),
                        ],
                    ),
                ],
            ),
        ],
    ),
    schemas.FoodCreate(
        name="Rau muống",
        aliases="rau muống nước, rau muống hạt, water spinach",
        category="Rau củ",
        thumbnail_url="https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500",
        overnight_out_policy="intact_produce",
        spoilage_signs=[
            "Lá nhớt hoặc mềm nhũn",
            "Lá vàng úa hoặc thâm đen lan rộng",
            "Mùi chua hoặc mùi thối",
            "Có đốm mốc",
        ],
        methods=[
            schemas.PreservationMethodCreate(
                method_label="Ngăn mát bọc giấy hút ẩm",
                storage_zone="Ngăn mát rau củ (5°C - 8°C)",
                shelf_life_text="3 - 4 ngày",
                min_hours=72,
                max_hours=96,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=True,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Nhặt bỏ lá vàng, lá sâu nhưng tuyệt đối KHÔNG rửa rau trước khi cho vào tủ lạnh "
                            "để tránh đọng nước gây úng."
                        ),
                        why_note="Độ ẩm dính trên lá thúc đẩy nấm mốc và làm rau nhanh nhớt, thối.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "vegetables/water_spinach/step1.jpg"
                        ),
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Dùng giấy báo hoặc khăn giấy khô quấn quanh bó rau để hút ẩm dư thừa, "
                            "sau đó cho vào túi nilon đục vài lỗ thoáng khí."
                        ),
                        why_note="Giấy hút ẩm, còn lỗ thoáng khí giúp rau không ẩm nhưng vẫn không héo.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "vegetables/water_spinach/step2.jpg"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="giấy báo",
                                alternatives=[
                                    "giấy A4 trắng không mực",
                                    "túi giấy kraft đựng bánh mì",
                                    "khăn vải cotton khô sạch",
                                ],
                            ),
                            schemas.MaterialSubstitute(
                                material="túi nilon",
                                alternatives=[
                                    "hộp đựng rau có khe thoáng",
                                    "túi giấy sạch",
                                ],
                            ),
                        ],
                    ),
                    schemas.PreservationStep(
                        step_number=3,
                        instruction=(
                            "Đặt nhẹ nhàng vào hộc đựng rau củ ở đáy tủ lạnh, "
                            "tránh để vật nặng đè lên làm dập lá."
                        ),
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "vegetables/water_spinach/step3.jpg"
                        ),
                    ),
                ],
            ),
        ],
    ),
    schemas.FoodCreate(
        name="Cà rốt",
        aliases="củ cải đỏ, carrot",
        category="Rau củ",
        thumbnail_url="https://images.unsplash.com/photo-1598170845058-32b9d6a5da37?w=500",
        overnight_out_policy="intact_produce",
        spoilage_signs=[
            "Củ mềm nhũn hoặc nhớt",
            "Có đốm mốc hoặc vùng thâm lan rộng",
            "Mùi chua hoặc mùi lạ",
            "Củ teo nhăn bất thường",
        ],
        methods=[
            schemas.PreservationMethodCreate(
                method_label="Ngăn mát (cắt cuống)",
                storage_zone="Ngăn mát (2°C - 5°C)",
                shelf_life_text="2 - 3 tuần",
                min_hours=336,
                max_hours=504,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=True,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Cắt bỏ phần cuống lá xanh sát đầu củ vì phần cuống sẽ hút ngược độ ẩm "
                            "làm củ nhanh mềm héo."
                        ),
                        why_note="Cuống lá tiếp tục hút nước từ củ, nên cắt cuống giúp cà rốt giữ độ giòn lâu.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "vegetables/carrot/cool/step1.webp"
                        ),
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Lau sạch đất bám bằng khăn khô (không rửa nước), bọc từng củ bằng giấy ăn "
                            "rồi cho vào túi zip để ngăn mát."
                        ),
                        why_note="Rửa nước trước khi cất giữ dư ẩm, còn giấy ăn sẽ hấp thụ độ ẩm dư.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "vegetables/carrot/cool/step2.webp"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="khăn khô",
                                alternatives=[
                                    "giấy ăn dày",
                                    "bàn chải mềm khô chải sạch đất",
                                ],
                            ),
                            schemas.MaterialSubstitute(
                                material="giấy ăn",
                                alternatives=[
                                    "giấy báo sạch",
                                    "khăn xô mỏng khô",
                                ],
                            ),
                            schemas.MaterialSubstitute(
                                material="túi zip",
                                alternatives=[
                                    "túi nilon sạch buộc hờ miệng",
                                    "hộp nhựa có nắp đậy",
                                ],
                            ),
                        ],
                    ),
                ],
            ),
            schemas.PreservationMethodCreate(
                method_label="Ngăn đông (chần sơ)",
                storage_zone="Ngăn đông (-18°C)",
                shelf_life_text="3 - 6 tháng",
                min_hours=2160,
                max_hours=4320,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=False,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Gọt vỏ, thái hạt lựu hoặc khoanh tròn rồi chần qua nước sôi 2 phút, "
                            "vớt ngay vào tô nước đá lạnh."
                        ),
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "vegetables/carrot/freeze/step1.jpg"
                        ),
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Để thật ráo nước, dàn đều vào túi zip ép hết khí và bảo quản trong ngăn đông."
                        ),
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "vegetables/carrot/freeze/step2.jpg"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="túi zip",
                                alternatives=[
                                    "hộp nhựa chia ngăn có nắp đậy kín",
                                    "túi nilon dày ép dẹp và buộc chặt",
                                ],
                            ),
                        ],
                    ),
                ],
            ),
        ],
    ),
    schemas.FoodCreate(
        name="Trứng gà ta",
        aliases="trứng gà, trứng vịt, egg",
        category="Sữa & Trứng",
        thumbnail_url="https://images.unsplash.com/photo-1582722872445-44dc5f7e3c8f?w=500",
        overnight_out_policy="check_storage",
        spoilage_signs=[
            "Vỏ trứng nứt hoặc rò rỉ",
            "Lòng trắng hoặc lòng đỏ đổi màu bất thường",
            "Có mùi hôi hoặc mùi lạ sau khi đập trứng",
            "Có vết mốc hoặc chất bẩn bất thường trên vỏ",
        ],
        methods=[
            schemas.PreservationMethodCreate(
                method_label="Ngăn mát (đầu to hướng lên)",
                storage_zone="Ngăn mát (3°C - 5°C)",
                shelf_life_text="3 - 4 tuần",
                min_hours=504,
                max_hours=672,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=True,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Không rửa trứng bằng nước trước khi cất vì sẽ làm mất lớp màng bảo vệ tự nhiên "
                            "chống vi khuẩn trên vỏ trứng."
                        ),
                        why_note="Lớp cuticle trên vỏ là hàng rào tự nhiên ngăn vi khuẩn xâm nhập bên trong.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "diary_egg/egg/step1.jpg"
                        ),
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Xếp trứng vào khay sao cho ĐẦU TO HƯỚNG LÊN TRÊN, đầu nhọn hướng xuống dưới "
                            "để giữ túi khí ổn định."
                        ),
                        why_note="Túi khí nằm ở đầu to; giữ hướng này hạn chế rung lắc và giảm loãng lòng đỏ.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "diary_egg/egg/step2.jpg"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="khay",
                                alternatives=[
                                    "vỉ giấy hoặc vỉ nhựa đi kèm lúc mua trứng",
                                    "hộp nhựa sâu lòng lót khăn mềm hoặc giấy vụn ở đáy",
                                ],
                            ),
                        ],
                    ),
                    schemas.PreservationStep(
                        step_number=3,
                        instruction=(
                            "Đặt khay trứng ở kệ giữa bên trong ngăn mát thay vì cánh cửa tủ "
                            "để tránh sốc nhiệt khi đóng mở."
                        ),
                        why_note="Nhiệt độ kệ giữa ổn định hơn cánh cửa, hạn chế thay đổi làm trứng kém tươi.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "diary_egg/egg/step3.jpg"
                        ),
                    ),
                ],
            ),
        ],
    ),
    schemas.FoodCreate(
        name="Cá hồi phi lê",
        aliases="cá hồi, salmon",
        category="Thịt cá",
        thumbnail_url="https://images.unsplash.com/photo-1599084993091-1cb5c0721cc6?w=500",
        overnight_out_policy="discard",
        spoilage_signs=[
            "Thịt cá nhớt hoặc dính bất thường",
            "Mùi chua, khai hoặc mùi lạ",
            "Thịt cá đổi màu xám đục bất thường",
            "Thịt bở nhũn, không còn săn chắc",
        ],
        methods=[
            schemas.PreservationMethodCreate(
                method_label="Ngăn mát (dùng trong ngày)",
                storage_zone="Ngăn đông mềm / Ngăn mát sâu (0°C - 2°C)",
                shelf_life_text="1 - 2 ngày",
                min_hours=24,
                max_hours=48,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=True,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Dùng khăn giấy thấm khô bề mặt miếng cá, bọc kín bằng màng bọc thực phẩm "
                            "để tránh ám mùi sang thực phẩm khác."
                        ),
                        why_note="Bề mặt khô và bao kín làm chậm vi khuẩn, đồng thời giữ mùi cá không lan.",
                            image_url=(
                                "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                                "storage/v1/object/public/food-guides/"
                                "meat/salmon/cool/step1.jpg"
                            ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="khăn giấy",
                                alternatives=[
                                    "khăn vải xô sạch thấm khô nhẹ nhàng",
                                ],
                            ),
                            schemas.MaterialSubstitute(
                                material="màng bọc thực phẩm",
                                alternatives=[
                                    "giấy nến gấp kín mép rồi cho vào hộp đậy nắp",
                                    "túi zip khóa kín miệng",
                                ],
                            ),
                        ],
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Đặt miếng cá lên trên một khay đá viên nhỏ bên trong ngăn mát "
                            "để giữ nhiệt độ luôn sát 0°C."
                        ),
                        why_note="Cá là thịt mềm, dễ hỏng; duy trì quanh 0°C làm chậm hư hỏng đáng kể.",
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/salmon/cool/step2.jpg"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="khay đá viên",
                                alternatives=[
                                    "túi gel giữ lạnh (đá khô tái sử dụng)",
                                    "chai nước lọc nhỏ đã cấp đông đặt sát hộp cá",
                                ],
                            ),
                        ],
                    ),
                ],
            ),
            schemas.PreservationMethodCreate(
                method_label="Ngăn đông (hút chân không)",
                storage_zone="Ngăn đông (-18°C)",
                shelf_life_text="2 - 3 tháng",
                min_hours=1440,
                max_hours=2160,
                source_reference=FOODKEEPER_REFERENCE,
                is_default=False,
                steps=[
                    schemas.PreservationStep(
                        step_number=1,
                        instruction=(
                            "Bọc chặt từng lát cá bằng màng bọc thực phẩm, sau đó cho vào túi zip hút chân không và bỏ vào ngăn đông."
                        ),
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/salmon/freeze/step1.jpg"
                        ),
                        substitutes=[
                            schemas.MaterialSubstitute(
                                material="túi zip hút chân không",
                                alternatives=[
                                    "túi zip thường nhúng ngập nước để đẩy hết khí rồi kéo khóa",
                                    "bọc thêm 1 lớp giấy bạc bên ngoài túi nilon buộc chặt",
                                ],
                            ),
                        ],
                    ),
                    schemas.PreservationStep(
                        step_number=2,
                        instruction=(
                            "Khi dùng, chuyển cá xuống ngăn mát rã đông từ từ qua đêm trước khi chế biến."
                        ),
                        image_url=(
                            "https://mukbjyxbbqjcfyakbltu.supabase.co/"
                            "storage/v1/object/public/food-guides/"
                            "meat/salmon/freeze/step2.jpg"
                        )
                    ),
                ],
            ),
        ],
    ),
]


def _backfill_seed_data(db: Session) -> None:
    for food_in in REAL_FOOD_DATA:
        food = db.query(models.Food).filter(models.Food.name == food_in.name).first()
        if food is None:
            continue

        food.spoilage_signs_json = json.dumps(
            food_in.spoilage_signs,
            ensure_ascii=False,
        )
        food.overnight_out_policy = food_in.overnight_out_policy
        for method_in in food_in.methods:
            method = (
                db.query(models.PreservationMethod)
                .filter(
                    models.PreservationMethod.food_id == food.id,
                    models.PreservationMethod.method_label == method_in.method_label,
                )
                .first()
            )
            if method is None:
                continue

            method.min_hours = method_in.min_hours
            method.max_hours = method_in.max_hours
            method.source_reference = method_in.source_reference
            stored_steps = json.loads(method.steps_json or "[]")
            source_steps = {step.step_number: step for step in method_in.steps}
            method_changed = False
            for stored_step in stored_steps:
                source_step = source_steps.get(stored_step.get("step_number"))
                if source_step is None:
                    continue
                if not stored_step.get("substitutes") and source_step.substitutes:
                    stored_step["substitutes"] = [
                        substitute.model_dump()
                        for substitute in source_step.substitutes
                    ]
                    method_changed = True
                if (
                    source_step.why_note
                    and stored_step.get("why_note") != source_step.why_note
                ):
                    stored_step["why_note"] = source_step.why_note
                    method_changed = True
                if (
                    source_step.image_url
                    and stored_step.get("image_url") != source_step.image_url
                ):
                    stored_step["image_url"] = source_step.image_url
                    method_changed = True

            if method_changed:
                method.steps_json = json.dumps(stored_steps, ensure_ascii=False)

    db.commit()


def run_seed():
    db = SessionLocal()
    try:
        if db.query(models.Food).count() > 0:
            _backfill_seed_data(db)
            print("Database already has data; seed and substitutes updated.")
            return
        for item in REAL_FOOD_DATA:
            crud.create_food_with_methods(db=db, food_in=item)
        print(f"Seeded {len(REAL_FOOD_DATA)} food records into ecofood.db.")
    finally:
        db.close()


if __name__ == "__main__":
    models.Base.metadata.create_all(bind=engine)
    migrations.upgrade_legacy_schema(engine)
    run_seed()