from sqlalchemy import Boolean, Column, ForeignKey, Integer, String, Text
from sqlalchemy.orm import relationship
from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    func,
)
from database import Base


class Food(Base):
    __tablename__ = "foods"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, index=True, nullable=False)
    aliases = Column(String, nullable=True)
    category = Column(String, index=True, nullable=False)
    thumbnail_url = Column(String, nullable=True)

    methods = relationship(
        "PreservationMethod",
        back_populates="food",
        cascade="all, delete-orphan",
    )


class PreservationMethod(Base):
    __tablename__ = "preservation_methods"

    id = Column(Integer, primary_key=True, index=True)
    food_id = Column(Integer, ForeignKey("foods.id"), nullable=False)
    method_label = Column(String, nullable=False)       # VD: "Ngăn mát (ngắn ngày)"
    storage_zone = Column(String, nullable=False)       # VD: "Ngăn mát"
    shelf_life_text = Column(String, nullable=False)    # VD: "1 - 2 ngày"
    is_default = Column(Boolean, default=False)
    steps_json = Column(Text, nullable=False)           # JSON list các bước + ảnh/video

    food = relationship("Food", back_populates="methods")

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