import math
import re

from sqlalchemy import Engine, inspect, text


_DURATION_FACTORS = (
    (("năm", "year"), 365 * 24),
    (("tháng", "month"), 30 * 24),
    (("tuần", "week"), 7 * 24),
    (("ngày", "day"), 24),
    (("giờ", "hour"), 1),
)


def _hours_from_shelf_life(shelf_life_text: str) -> tuple[int, int]:
    normalized = shelf_life_text.lower()
    factor = next(
        (
            multiplier
            for unit_names, multiplier in _DURATION_FACTORS
            if any(unit_name in normalized for unit_name in unit_names)
        ),
        None,
    )
    numbers = [
        float(value.replace(",", "."))
        for value in re.findall(r"\d+(?:[.,]\d+)?", normalized)
    ]
    if factor is None or not numbers:
        raise ValueError(f"Cannot derive hours from shelf life: {shelf_life_text!r}")

    return math.floor(min(numbers) * factor), math.ceil(max(numbers) * factor)


def upgrade_legacy_schema(engine: Engine) -> None:
    """Add the new food and preservation columns to an existing SQLite database."""
    inspector = inspect(engine)
    tables = set(inspector.get_table_names())
    if not {"foods", "preservation_methods"}.issubset(tables):
        raise RuntimeError(
            "Create the SQLAlchemy tables before upgrading legacy columns"
        )

    food_columns = {column["name"] for column in inspector.get_columns("foods")}
    method_columns = {
        column["name"]
        for column in inspector.get_columns("preservation_methods")
    }
    added_min_hours = "min_hours" not in method_columns
    added_max_hours = "max_hours" not in method_columns

    with engine.begin() as connection:
        if "spoilage_signs_json" not in food_columns:
            connection.execute(
                text(
                    "ALTER TABLE foods ADD COLUMN "
                    "spoilage_signs_json TEXT NOT NULL DEFAULT '[]'"
                )
            )
        if "overnight_out_policy" not in food_columns:
            connection.execute(
                text(
                    "ALTER TABLE foods ADD COLUMN "
                    "overnight_out_policy VARCHAR(24) NOT NULL "
                    "DEFAULT 'check_storage'"
                )
            )
        if added_min_hours:
            connection.execute(
                text(
                    "ALTER TABLE preservation_methods ADD COLUMN "
                    "min_hours INTEGER NOT NULL DEFAULT 24"
                )
            )
        if added_max_hours:
            connection.execute(
                text(
                    "ALTER TABLE preservation_methods ADD COLUMN "
                    "max_hours INTEGER NOT NULL DEFAULT 48"
                )
            )
        if "source_reference" not in method_columns:
            connection.execute(
                text(
                    "ALTER TABLE preservation_methods ADD COLUMN "
                    "source_reference VARCHAR"
                )
            )

        if added_min_hours or added_max_hours:
            rows = connection.execute(
                text(
                    "SELECT id, shelf_life_text "
                    "FROM preservation_methods"
                )
            ).mappings()
            for row in rows:
                try:
                    min_hours, max_hours = _hours_from_shelf_life(
                        row["shelf_life_text"]
                    )
                except ValueError as error:
                    raise ValueError(
                        "Could not safely migrate preservation method "
                        f"{row['id']}: {error}"
                    ) from error

                values = {}
                if added_min_hours:
                    values["min_hours"] = min_hours
                if added_max_hours:
                    values["max_hours"] = max_hours
                assignments = ", ".join(
                    f"{column} = :{column}" for column in values
                )
                connection.execute(
                    text(
                        "UPDATE preservation_methods "
                        f"SET {assignments} WHERE id = :id"
                    ),
                    {"id": row["id"], **values},
                )
