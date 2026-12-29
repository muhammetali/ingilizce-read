import pytest
from django.db.models import ProtectedError

from apps.content.tests.factories import make_story
from apps.pipeline.models import Job, LlmCall

pytestmark = pytest.mark.django_db


def test_a_new_job_is_ready_to_run():
    job = Job.objects.create(kind=Job.Kind.PRODUCE_STORY)
    assert (job.status, job.attempts, job.max_attempts) == (Job.Status.QUEUED, 0, 3)
    assert job.run_after <= job.created_at


def test_the_cost_record_outlives_the_story():
    story = make_story()
    job = Job.objects.create(kind=Job.Kind.PRODUCE_STORY, story=story)
    call = LlmCall.objects.create(job=job, purpose="story", provider="fake", model="fake", request={})
    story.delete()
    job.refresh_from_db()
    assert job.story is None
    assert job.llm_calls.get() == call
    with pytest.raises(ProtectedError):
        job.delete()
