#!/usr/bin/env python3
"""
End-to-end LIVE test suite for BAYT AI Autonomous Deep Research Engine.
Executes REAL retrieval across live external APIs + local canonical Tanzil/Hadith DB
for all 8 required test queries + follow-up context reuse + ingestion FTS5 check.
"""

import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from backend.bayt_ai.db import ResearchDB
from backend.bayt_ai.ingestion import ingest_document
from backend.bayt_ai.orchestrator import run_deep_research_stream

QUERIES = [
    ("Khalid ibn al-Walid", "deep"),
    ("Battle of Badr", "deep"),
    ("Treaty of Hudaybiyyah", "deep"),
    ("Compilation of the Quran", "deep"),
    ("Imam al-Bukhari", "deep"),
    ("History of the Umayyad Caliphate", "deep"),
    ("17 Ramadan 2 AH", "detailed"),
    ("Umar", "deep"),
]


def main():
    with tempfile.TemporaryDirectory() as tmp:
        db = ResearchDB(Path(tmp) / "test_research.db")

        # Test document ingestion pipeline
        ing = ingest_document(
            db,
            doc_title="Sample Historical Note — Battle of Badr",
            text="Classical historians including Ibn Hisham and al-Tabari discuss the strategic placement at the wells of Badr in 2 AH.",
            author="Editorial Verification Fixture",
            license_note="CC BY 4.0",
        )
        assert ing["chunksIndexed"] >= 1, "Ingestion failed"
        print(f"[PASS] Document Ingestion (FTS5): {ing['chunksIndexed']} chunk(s), sha256={ing['sha256'][:12]}")

        badr_session = None
        results = []
        for q, depth in QUERIES:
            stages = []
            report = None
            for ev in run_deep_research_stream(db, query=q, depth=depth):
                if ev["event"] == "progress":
                    stages.append(ev["stage"])
                elif ev["event"] == "complete":
                    report = ev["report"]
            assert report is not None, f"No report for {q}"
            bib = report["bibliography"]
            ver = report["verification"]
            assert len(bib) > 0, f"Zero sources retrieved for {q}"
            assert "understanding_query" in stages and "verifying_references" in stages and "preparing_report" in stages
            assert len(ver["invalidQuranRefs"]) == 0, f"Invalid Quran refs for {q}: {ver['invalidQuranRefs']}"
            if q == "Battle of Badr":
                badr_session = report["sessionId"]

            row = {
                "query": q,
                "depth": depth,
                "sources": len(bib),
                "sourceGroups": ver["independentSourceGroups"],
                "primary": ver["primarySourcesCount"],
                "academic": ver["academicSourcesCount"],
                "verifiedQuranRefs": ver["verifiedQuranRefs"],
                "ambiguous": ver["isAmbiguousQuery"],
                "corroboration": ver["corroborationLevel"],
                "durationMs": report["durationMs"],
                "synthesisMode": report["synthesisMode"],
                "connectors": report["connectorOutcomes"],
            }
            results.append(row)
            print(
                f"[PASS] {q:34s} | srcs={row['sources']:2d} | groups={row['sourceGroups']} "
                f"| primary={row['primary']} | acad={row['academic']} | ambig={row['ambiguous']} "
                f"| {row['durationMs']}ms"
            )

        # Verify follow-up reuses previously retrieved sources in the same session!
        assert badr_session is not None
        fu_report = None
        for ev in run_deep_research_stream(
            db,
            query="Which details of Battle of Badr are disputed?",
            depth="detailed",
            session_id=badr_session,
            followup_context="Initial query: Battle of Badr",
        ):
            if ev["event"] == "complete":
                fu_report = ev["report"]
        assert fu_report is not None and len(fu_report["bibliography"]) >= results[1]["sources"]
        print(f"[PASS] Follow-up Session Reuse: session={badr_session}, sources_retained={len(fu_report['bibliography'])}")

        # Save live test output summary for verification artifact
        out_path = ROOT / "backend" / "tests" / "live_test_results.json"
        out_path.write_text(json.dumps({"results": results, "metrics": db.get_metrics()}, indent=2), encoding="utf-8")
        print(f"\nSaved live test report to {out_path}")
        print("METRICS:", json.dumps(db.get_metrics()))


if __name__ == "__main__":
    main()
