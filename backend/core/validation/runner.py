import subprocess
import json
from pathlib import Path
from sqlalchemy.orm import Session
from models.models import ValidationJob
from datetime import datetime
def run_validation_async(job_id: int, db: Session):
    """Run the validation script and update job status."""
    try:
        # Update status to running
        job = db.query(ValidationJob).filter(ValidationJob.id == job_id).first()
        job.status = "running"
        job.current_step = "Building validation cohort"
        job.progress = 10
        db.commit()

        # Run the existing validation script as a subprocess
        script_path = Path(__file__).parent.parent.parent / "scripts" / "validate_model.py"
        result = subprocess.run(
            ["python", str(script_path)],
            capture_output=True,
            text=True,
            cwd=Path(__file__).parent.parent.parent
        )
        
        if result.returncode != 0:
            raise Exception(result.stderr)
        
        # Parse output to extract metrics
        # (Alternatively, have the script write a JSON file)
        metrics_file = Path("reports/validation_metrics.json")
        if metrics_file.exists():
            with open(metrics_file) as f:
                metrics = json.load(f)
        else:
            metrics = {"error": "No metrics file generated"}
        
        job.status = "completed"
        job.progress = 100
        job.current_step = "Validation complete"
        job.completed_at = datetime.now(datetime.timezone.utc)()
        job.metrics_json = metrics
        job.report_path = str(Path("reports/validation_report.md"))
        db.commit()
        
    except Exception as e:
        job.status = "failed"
        job.error_message = str(e)
        db.commit()