import json
import os
from typing import List, Optional

from fastapi import Depends, FastAPI, File, HTTPException, Query, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy import func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

import crud
import models
import schemas
from ai_vision import analyze_food_image
from database import engine, get_db

models.Base.metadata.create_all(bind=engine)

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
    return int(total or 0)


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
        mime_type = file.content_type or "image/jpeg"
        if mime_type not in ("image/jpeg", "image/png", "image/webp"):
            mime_type = "image/jpeg"

        items = analyze_food_image(
            image_bytes=image_bytes,
            mime_type=mime_type,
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
        mime_type = file.content_type or "image/jpeg"
        if mime_type not in ("image/jpeg", "image/png", "image/webp"):
            mime_type = "image/jpeg"

        items = analyze_food_image(
            image_bytes=image_bytes,
            mime_type=mime_type,
            known_foods=known_foods,
            is_receipt=False,
        )
        return {"items": items}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Lỗi quét hóa đơn: {str(e)}")
