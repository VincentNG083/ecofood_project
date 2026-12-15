import json
from datetime import date, datetime, time, timedelta, timezone
from typing import List, Optional
from sqlalchemy.orm import Session
import models, schemas


def search_foods(db: Session, query: Optional[str] = None, category: Optional[str] = None) -> List[models.Food]:
    q = db.query(models.Food)
    if category:
        q = q.filter(models.Food.category == category)
    if query:
        pattern = f"%{query.strip()}%"
        q = q.filter(
            (models.Food.name.ilike(pattern)) | (models.Food.aliases.ilike(pattern))
        )
    return q.all()


def get_food_by_id(db: Session, food_id: int) -> Optional[models.Food]:
    return db.query(models.Food).filter(models.Food.id == food_id).first()


def create_food_with_methods(db: Session, food_in: schemas.FoodCreate) -> models.Food:
    db_food = models.Food(
        name=food_in.name,
        aliases=food_in.aliases,
        category=food_in.category,
        thumbnail_url=food_in.thumbnail_url,
        spoilage_signs_json=json.dumps(
            food_in.spoilage_signs,
            ensure_ascii=False,
        ),
        overnight_out_policy=food_in.overnight_out_policy,
    )
    db.add(db_food)
    db.flush()  # Lấy db_food.id trước khi commit

    for m in food_in.methods:
        db_method = models.PreservationMethod(
            food_id=db_food.id,
            method_label=m.method_label,
            storage_zone=m.storage_zone,
            shelf_life_text=m.shelf_life_text,
            min_hours=m.min_hours,
            max_hours=m.max_hours,
            source_reference=m.source_reference,
            is_default=m.is_default,
            steps_json=json.dumps([step.model_dump() for step in m.steps], ensure_ascii=False),
        )
        db.add(db_method)

    db.commit()
    db.refresh(db_food)
    return db_food


def calculate_dynamic_expiry(
    method: models.PreservationMethod,
    initial_condition: str,
    package_expiry: Optional[date] = None,
    now: Optional[datetime] = None,
) -> datetime:
    current_time = now or datetime.now(timezone.utc)
    if current_time.tzinfo is None:
        current_time = current_time.replace(tzinfo=timezone.utc)
    else:
        current_time = current_time.astimezone(timezone.utc)

    if initial_condition == "overnight_out":
        raise ValueError("Food left out overnight must not be stored")
    if initial_condition == "room_temp_few_hours" and package_expiry is None:
        duration_hours = method.min_hours * 0.5
    elif initial_condition == "fresh":
        duration_hours = method.max_hours
    elif initial_condition == "room_temp_few_hours":
        duration_hours = method.max_hours * 0.5
    else:
        raise ValueError(f"Unsupported initial condition: {initial_condition}")

    estimated_expiry = current_time + timedelta(hours=duration_hours)
    if package_expiry is not None:
        package_deadline = datetime.combine(
            package_expiry,
            time.max,
            tzinfo=timezone.utc,
        )
        estimated_expiry = min(estimated_expiry, package_deadline)
    return estimated_expiry


def storage_priority_alert(initial_condition: str) -> bool:
    return initial_condition == "room_temp_few_hours"


def storage_item_response(item: models.StoredItem) -> schemas.StoredItemResponse:
    return schemas.StoredItemResponse(
        id=item.id,
        food_id=item.food_id,
        method_id=item.method_id,
        food_name=item.food.name,
        category=item.food.category,
        method_label=item.method.method_label,
        storage_zone=item.method.storage_zone,
        shelf_life_text=item.method.shelf_life_text,
        initial_condition=item.initial_condition,
        package_expiry=item.package_expiry,
        stored_at=item.stored_at,
        estimated_expiry=item.estimated_expiry,
        status=item.status,
        priority_alert=item.priority_alert,
    )


def list_storage_items(db: Session, device_id: str) -> List[models.StoredItem]:
    now = datetime.now(timezone.utc)
    items = (
        db.query(models.StoredItem)
        .filter(
            models.StoredItem.device_id == device_id,
            models.StoredItem.status.in_(("safe", "use_soon", "expired")),
        )
        .all()
    )

    for item in items:
        expiry = item.estimated_expiry
        if expiry.tzinfo is None:
            expiry = expiry.replace(tzinfo=timezone.utc)
        else:
            expiry = expiry.astimezone(timezone.utc)

        if expiry <= now:
            item.status = "expired"
        elif item.priority_alert or expiry <= now + timedelta(hours=24):
            item.status = "use_soon"
        else:
            item.status = "safe"

    if items:
        db.commit()
        for item in items:
            db.refresh(item)

    urgency = {"expired": 0, "use_soon": 1, "safe": 2}
    return sorted(
        items,
        key=lambda item: (
            urgency[item.status],
            item.estimated_expiry,
            not item.priority_alert,
        ),
    )
