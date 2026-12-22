"""
PostgreSQL Database Initialization Script for Sugarcane Disease Classification.
Connects to local PostgreSQL server and safely creates 'sugarcane_disease_db' if it does not already exist.
"""

import os
from dotenv import load_dotenv
import psycopg2
from psycopg2.extensions import ISOLATION_LEVEL_AUTOCOMMIT
import urllib.parse

load_dotenv()

raw_url = os.getenv("DATABASE_URL")

if raw_url and "postgres" in raw_url:
    parsed = urllib.parse.urlparse(raw_url)
    user = parsed.username or "postgres"
    password = urllib.parse.unquote(parsed.password) if parsed.password else ""
    host = parsed.hostname or "localhost"
    port = parsed.port or 5432
    target_db = parsed.path.lstrip("/") or "sugarcane_disease_db"
else:
    user = "postgres"
    password = "Rishab@2005"
    host = "localhost"
    port = 5432
    target_db = "sugarcane_disease_db"

print(f"Connecting to PostgreSQL at {host}:{port} as user '{user}'...")
try:
    conn = psycopg2.connect(
        dbname="postgres",
        user=user,
        password=password,
        host=host,
        port=port
    )
    conn.set_isolation_level(ISOLATION_LEVEL_AUTOCOMMIT)
    cur = conn.cursor()

    cur.execute("SELECT 1 FROM pg_catalog.pg_database WHERE datname = %s;", (target_db,))
    exists = cur.fetchone()
    if not exists:
        print(f"Database '{target_db}' does not exist. Creating database '{target_db}'...")
        cur.execute(f'CREATE DATABASE "{target_db}";')
        print(f"Database '{target_db}' created successfully.")
    else:
        print(f"Database '{target_db}' already exists. No recreation needed.")

    cur.close()
    conn.close()
    print("PostgreSQL connection and database check completed successfully!")
except Exception as e:
    print(f"Error initializing PostgreSQL: {e}")
    raise
