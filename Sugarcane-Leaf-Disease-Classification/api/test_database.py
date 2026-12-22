"""
PostgreSQL Database Verification & CRUD Test Suite.
Validates:
  1. DATABASE_URL presence
  2. PostgreSQL active connection
  3. Database target name verification
  4. Table creation via SQLAlchemy
  5. Test record insertion
  6. Query retrieval
  7. Test record cleanup
"""

import os
import sys
from dotenv import load_dotenv
from sqlalchemy import text
from api.database import engine, Base, SessionLocal
from api.models import Prediction

load_dotenv()


def run_database_tests() -> bool:
    print("=" * 60)
    print("RUNNING POSTGRESQL DATABASE INTEGRATION TEST")
    print("=" * 60)

    # 1. Check DATABASE_URL
    db_url = os.getenv("DATABASE_URL")
    assert db_url is not None and len(db_url) > 0, "DATABASE_URL is not set in environment!"
    print("[PASSED] DATABASE_URL environment variable is present.")

    # 2. Test Connection & DB Name
    with engine.connect() as conn:
        result = conn.execute(text("SELECT current_database(), version();")).fetchone()
        current_db, pg_version = result[0], result[1]
        assert current_db == "sugarcane_disease_db", f"Expected database 'sugarcane_disease_db', got '{current_db}'"
        print(f"[PASSED] Connected to PostgreSQL Database: '{current_db}'")
        print(f"         PostgreSQL Version: {pg_version[:50]}...")

    # 3. Create Tables
    Base.metadata.create_all(bind=engine)
    print("[PASSED] SQLAlchemy tables initialized successfully in PostgreSQL.")

    # 4. Insert Test Record
    db = SessionLocal()
    test_img = "database_test_image.jpg"
    test_cls = "Red Rot"
    test_conf = 0.95
    test_model = "ResNet50"

    try:
        test_record = Prediction(
            image_name=test_img,
            predicted_class=test_cls,
            confidence=test_conf,
            model_name=test_model
        )
        db.add(test_record)
        db.commit()
        db.refresh(test_record)
        test_id = test_record.id
        print(f"[PASSED] Inserted test prediction record with ID: #{test_id}")

        # 5. Query Test Record
        queried = db.query(Prediction).filter(Prediction.id == test_id).first()
        assert queried is not None, "Failed to query test record from PostgreSQL!"
        assert queried.image_name == test_img
        assert queried.predicted_class == test_cls
        assert queried.confidence == test_conf
        assert queried.model_name == test_model
        print(f"[PASSED] Queried test record #{test_id}: {queried.predicted_class} ({queried.confidence*100:.1f}%) via {queried.model_name}")

        # 6. Clean up Test Record
        db.delete(queried)
        db.commit()
        verify_deleted = db.query(Prediction).filter(Prediction.id == test_id).first()
        assert verify_deleted is None, "Failed to delete test record during cleanup!"
        print(f"[PASSED] Successfully cleaned up test record #{test_id} from PostgreSQL.")

    finally:
        db.close()

    print("=" * 60)
    print("ALL POSTGRESQL DATABASE INTEGRATION TESTS PASSED!")
    print("=" * 60)
    return True


if __name__ == "__main__":
    success = run_database_tests()
    sys.exit(0 if success else 1)
