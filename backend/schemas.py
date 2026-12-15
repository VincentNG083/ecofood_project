import json
from datetime import date, datetime
from typing import Any, Dict, List, Literal, Optional
from pydantic import BaseModel, ConfigDict, Field, model_validator


def _parse_json_string_list(value: Any, field_name: str) -> List[str]:
    if isinstance(value, str):
        value = json.loads(value or "[]")
    if value is None:
        return []
    if not isinstance(value, list) or not all(isinstance(item, str) for item in value):
        raise ValueError(f"{field_name} must be a JSON list of strings")
    return value


class MaterialSubstitute(BaseModel):
    material: str
    alternatives: List[str] = Field(default_factory=list)

class PreservationStep(BaseModel):
    step_number: int
    instruction: str
    image_url: Optional[str] = None
    video_url: Optional[str] = None
    why_note: Optional[str] = Field(default=None, max_length=160)
    substitutes: List[MaterialSubstitute] = Field(default_factory=list)

class PreservationMethodBase(BaseModel):
    method_label: str
    storage_zone: str
    shelf_life_text: str
    min_hours: int = Field(ge=0)
    max_hours: int = Field(gt=0)
    source_reference: Optional[str] = None
    is_default: bool = False
    steps: List[PreservationStep]

    @model_validator(mode="after")
    def validate_hour_range(self) -> "PreservationMethodBase":
        if self.min_hours > self.max_hours:
            raise ValueError("min_hours cannot be greater than max_hours")
        return self


class PreservationMethodCreate(PreservationMethodBase):
    pass


class PreservationMethodResponse(PreservationMethodBase):
    id: int
    food_id: int

    model_config = ConfigDict(from_attributes=True)

    @model_validator(mode="before")
    @classmethod
    def parse_steps_from_db(cls, data: Any) -> Any:
        # Xử lý khi đầu vào là SQLAlchemy model object (từ DB trả về)
        if hasattr(data, "steps_json"):
            steps_raw = getattr(data, "steps_json")
            steps_parsed = json.loads(steps_raw) if steps_raw else []
            return {
                "id": data.id,
                "food_id": data.food_id,
                "method_label": data.method_label,
                "storage_zone": data.storage_zone,
                "shelf_life_text": data.shelf_life_text,
                "min_hours": data.min_hours,
                "max_hours": data.max_hours,
                "source_reference": data.source_reference,
                "is_default": data.is_default,
                "steps": steps_parsed,
            }

        # Xử lý khi đầu vào là dict (ví dụ build dict thủ công)
        if isinstance(data, dict) and "steps_json" in data and "steps" not in data:
            steps_raw = data.get("steps_json")
            data = {
                **data,
                "steps": json.loads(steps_raw) if steps_raw else [],
            }

        return data


class FoodBase(BaseModel):
    name: str
    aliases: Optional[str] = None
    category: str
    thumbnail_url: Optional[str] = None
    spoilage_signs: List[str] = Field(default_factory=list)
    overnight_out_policy: Literal[
        "discard",
        "intact_produce",
        "check_storage",
    ] = "check_storage"


class FoodCreate(FoodBase):
    methods: List[PreservationMethodCreate] = []


class FoodResponse(FoodBase):
    id: int
    methods: List[PreservationMethodResponse] = []

    model_config = ConfigDict(from_attributes=True)

    @model_validator(mode="before")
    @classmethod
    def parse_spoilage_signs_from_db(cls, data: Any) -> Any:
        if hasattr(data, "spoilage_signs_json"):
            return {
                "id": data.id,
                "name": data.name,
                "aliases": data.aliases,
                "category": data.category,
                "thumbnail_url": data.thumbnail_url,
                "spoilage_signs": _parse_json_string_list(
                    data.spoilage_signs_json,
                    "spoilage_signs",
                ),
                "overnight_out_policy": data.overnight_out_policy,
                "methods": data.methods,
            }
        if isinstance(data, dict) and "spoilage_signs_json" in data:
            data = {
                **data,
                "spoilage_signs": _parse_json_string_list(
                    data["spoilage_signs_json"],
                    "spoilage_signs",
                ),
            }
        return data


class TaskCompletionRequest(BaseModel):
    device_id: str = Field(min_length=16, max_length=64)
    food_id: int = Field(gt=0)
    method_id: int = Field(gt=0)
    completed_step_numbers: List[int] = Field(min_length=1)


class TaskCompletionResponse(BaseModel):
    xp_awarded: int
    total_xp: int
    already_completed: bool


StorageCondition = Literal["fresh", "room_temp_few_hours", "overnight_out"]
StorageStatus = Literal["safe", "use_soon", "expired", "consumed", "discarded"]


class StoredItemCreate(BaseModel):
    device_id: str = Field(min_length=16, max_length=64)
    food_id: int = Field(gt=0)
    method_id: int = Field(gt=0)
    initial_condition: Optional[StorageCondition] = None
    package_expiry: Optional[date] = None

    @model_validator(mode="after")
    def require_condition_or_expiry(self) -> "StoredItemCreate":
        if self.initial_condition is None and self.package_expiry is None:
            raise ValueError("Provide initial_condition or package_expiry")
        return self


class StoredItemResponse(BaseModel):
    id: int
    food_id: int
    method_id: int
    food_name: str
    category: str
    method_label: str
    storage_zone: str
    shelf_life_text: str
    initial_condition: StorageCondition
    package_expiry: Optional[date]
    stored_at: datetime
    estimated_expiry: datetime
    status: StorageStatus
    priority_alert: bool


class StoredItemCreateResponse(BaseModel):
    requires_sensory_check: bool
    spoilage_signs: List[str] = Field(default_factory=list)
    overnight_out_policy: Literal[
        "discard",
        "intact_produce",
        "check_storage",
    ] = "check_storage"
    item: Optional[StoredItemResponse] = None


class SensoryCheckRequest(BaseModel):
    device_id: str = Field(min_length=16, max_length=64)
    food_id: int = Field(gt=0)
    answers: Dict[str, bool]
    initial_condition: StorageCondition = "overnight_out"
    is_intact: Optional[bool] = None
    method_id: Optional[int] = Field(default=None, gt=0)
    package_expiry: Optional[date] = None
    storage_context: Optional[
        Literal[
            "chilled_or_label_requires",
            "no_cold_requirement",
            "unknown",
        ]
    ] = None


class SensoryCheckResponse(BaseModel):
    action: Literal["cook_today", "use_today", "check_storage", "discard"]
    has_spoilage_signs: bool
    message: str
    item: Optional[StoredItemResponse] = None


class StoredItemUpdate(BaseModel):
    status: Optional[Literal["consumed", "discarded"]] = None
    method_id: Optional[int] = Field(default=None, gt=0)

    @model_validator(mode="after")
    def require_update(self) -> "StoredItemUpdate":
        if self.status is None and self.method_id is None:
            raise ValueError("Provide status or method_id")
        return self


class StoredItemUpdateResponse(BaseModel):
    item: StoredItemResponse
    xp_awarded: int = 0
    total_xp: int