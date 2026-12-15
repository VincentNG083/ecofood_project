from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Column,
    Date,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    func,
    text,
)
from sqlalchemy.orm import relationship
from database import Base


class Food(Base):
    __tablename__ = "foods"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, index=True, nullable=False)
    aliases = Column(String, nullable=True)
    category = Column(String, index=True, nullable=False)
    thumbnail_url = Column(String, nullable=True)
    spoilage_signs_json = Column(
        Text,
        nullable=False,
        default="[]",
        server_default=text("'[]'"),
    )
    overnight_out_policy = Column(
        String(24),
        nullable=False,
        default="check_storage",
        server_default=text("'check_storage'"),
    )

    methods = relationship(
        "PreservationMethod",
        back_populates="food",
        cascade="all, delete-orphan",
    )


class PreservationMethod(Base):
    __tablename__ = "preservation_methods"
    __table_args__ = (
        CheckConstraint(
            "min_hours <= max_hours",
            name="ck_preservation_methods_hour_range",
        ),
    )

    id = Column(Integer, primary_key=True, index=True)
    food_id = Column(Integer, ForeignKey("foods.id"), nullable=False)
    method_label = Column(String, nullable=False)       # VD: "Ngăn mát (ngắn ngày)"
    storage_zone = Column(String, nullable=False)       # VD: "Ngăn mát"
    shelf_life_text = Column(String, nullable=False)    # VD: "1 - 2 ngày"
    min_hours = Column(Integer, nullable=False)
    max_hours = Column(Integer, nullable=False)
    source_reference = Column(String, nullable=True)
    is_default = Column(Boolean, default=False)
    steps_json = Column(Text, nullable=False)           # JSON list các bước + ảnh/video

    food = relationship("Food", back_populates="methods")


class StoredItem(Base):
    __tablename__ = "stored_items"
    __table_args__ = (
        CheckConstraint(
            "initial_condition IN ('fresh', 'room_temp_few_hours', 'overnight_out')",
            name="ck_stored_items_initial_condition",
        ),
        CheckConstraint(
            "status IN ('safe', 'use_soon', 'expired', 'consumed', 'discarded')",
            name="ck_stored_items_status",
        ),
    )

    id = Column(Integer, primary_key=True, index=True)
    device_id = Column(String(64), nullable=False, index=True)
    food_id = Column(Integer, ForeignKey("foods.id"), nullable=False)
    method_id = Column(Integer, ForeignKey("preservation_methods.id"), nullable=False)
    initial_condition = Column(String(32), nullable=False)
    package_expiry = Column(Date, nullable=True)
    stored_at = Column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )
    estimated_expiry = Column(DateTime(timezone=True), nullable=False)
    status = Column(
        String(16),
        nullable=False,
        default="safe",
        server_default=text("'safe'"),
    )
    priority_alert = Column(
        Boolean,
        nullable=False,
        default=False,
        server_default=text("0"),
    )
    xp_awarded = Column(
        Boolean,
        nullable=False,
        default=False,
        server_default=text("0"),
    )

    food = relationship("Food")
    method = relationship("PreservationMethod")


class TaskCompletion(Base):
    __tablename__ = "task_completions"
    __table_args__ = (
        UniqueConstraint(
            "device_id",
            "food_id",
            "method_id",
            name="uq_task_completion_device_food_method",
        ),
    )

    id = Column(Integer, primary_key=True, index=True)
    device_id = Column(String(64), nullable=False)
    food_id = Column(Integer, ForeignKey("foods.id"), nullable=False)
    method_id = Column(
        Integer,
        ForeignKey("preservation_methods.id"),
        nullable=False,
    )
    xp_awarded = Column(Integer, nullable=False)
    completed_at = Column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )
