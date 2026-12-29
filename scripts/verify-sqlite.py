"""Verify the opt-in Python runtime and interchange with Debian SQLite."""

import sqlite3
import subprocess
import sys
import tempfile
from contextlib import closing
from pathlib import Path


def exercise(path, step, private):
    maps = Path("/proc/self/maps").read_text()
    assert ("/opt/sqlite/lib/libsqlite3.so.0" in maps) == private
    if private:
        assert sqlite3.sqlite_version == "3.55.0", sqlite3.sqlite_version
    else:
        assert "/libsqlite3.so.0" in maps
    with closing(sqlite3.connect(path)) as db:
        options = {name for name, in db.execute("PRAGMA compile_options")}
        for feature in ("SESSION", "PREUPDATE_HOOK", "COLUMN_METADATA", "FTS3", "FTS4", "UNLOCK_NOTIFY"):
            assert f"ENABLE_{feature}" in options, feature
        if step == 0:
            assert db.execute("PRAGMA journal_mode=WAL").fetchone() == ("wal",)
            db.executescript("""
                CREATE VIRTUAL TABLE docs USING fts5(title);
                CREATE VIRTUAL TABLE tree USING rtree(id,lo,hi);
                INSERT INTO tree VALUES(1,2,3);
                CREATE TABLE objects(k INTEGER PRIMARY KEY, v BLOB);
                INSERT INTO objects VALUES(-1,NULL);
                DELETE FROM objects ORDER BY k LIMIT 1;
            """)
        assert db.execute("PRAGMA journal_mode").fetchone() == ("wal",)
        assert db.execute("SELECT id, sqrt(4), json_valid('{}') FROM tree WHERE lo>=1").fetchone() == (1, 2, 1)
        assert db.execute("SELECT * FROM objects ORDER BY k").fetchall() == [(i, bytes([i])) for i in range(step)]
        assert db.execute("SELECT count(*) FROM docs WHERE docs MATCH 'image'").fetchone() == (step,)
        db.execute("INSERT INTO docs VALUES(?)", (f"image {step}",))
        db.execute("INSERT INTO objects VALUES(?,?)", (step, bytes([step])))
        db.execute("INSERT INTO docs(docs) VALUES('integrity-check')")
        db.commit()
        assert db.execute("PRAGMA integrity_check").fetchall() == [("ok",)]
    print("Private" if private else "System", "SQLite", sqlite3.sqlite_version, "step", step, "OK")


if __name__ == "__main__":
    if len(sys.argv) > 1:
        exercise(sys.argv[1], int(sys.argv[2]), sys.argv[3] == "python-sqlite")
    else:
        # Reopen the same file with the other runtime, then return to the creator.
        with tempfile.TemporaryDirectory() as root:
            for first, second in (("python", "python-sqlite"), ("python-sqlite", "python")):
                path = Path(root) / f"{first}.db"
                for step, command in enumerate((first, second, first)):
                    subprocess.run([command, __file__, path, str(step), command], check=True)
