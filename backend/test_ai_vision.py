import os
import unittest
from types import SimpleNamespace
from unittest.mock import patch

from google.genai import errors

import ai_vision


class FakeModels:
    def __init__(self, results):
        self.results = iter(results)
        self.called_models = []

    def generate_content(self, **kwargs):
        self.called_models.append(kwargs["model"])
        result = next(self.results)
        if isinstance(result, Exception):
            raise result
        return result


class GeminiFallbackTests(unittest.TestCase):
    def test_retries_then_uses_models_in_configured_order(self):
        response = SimpleNamespace(parsed=SimpleNamespace(items=["Rau muống"]))
        models = FakeModels(
            [
                errors.APIError(503, {"error": {"message": "busy"}}),
                errors.APIError(503, {"error": {"message": "busy"}}),
                response,
            ]
        )
        client = SimpleNamespace(models=models)

        with patch.dict(os.environ, {"GEMINI_MODEL_FALLBACKS": ""}):
            with patch.object(ai_vision.time, "sleep") as sleep:
                with patch.object(ai_vision.random, "uniform", return_value=0):
                    result = ai_vision._generate_content_with_fallback(
                        client=client,
                        contents=[],
                        config=None,
                    )

        self.assertIs(result, response)
        self.assertEqual(
            models.called_models,
            [
                "gemini-4-hydrogen",
                "gemini-4-hydrogen",
                "gemini-3.5-flash-lite",
            ],
        )
        sleep.assert_called_once_with(0.5)

    def test_does_not_retry_non_transient_api_errors(self):
        models = FakeModels([errors.APIError(400, {"error": {"message": "bad request"}})])
        client = SimpleNamespace(models=models)

        with patch.dict(os.environ, {"GEMINI_MODEL_FALLBACKS": ""}):
            with self.assertRaises(errors.APIError):
                ai_vision._generate_content_with_fallback(
                    client=client,
                    contents=[],
                    config=None,
                )

        self.assertEqual(models.called_models, ["gemini-4-hydrogen"])

    def test_raises_service_unavailable_after_all_models_fail(self):
        failures = [
            errors.APIError(503, {"error": {"message": "busy"}})
            for _ in range(6)
        ]
        models = FakeModels(failures)
        client = SimpleNamespace(models=models)

        with patch.dict(os.environ, {"GEMINI_MODEL_FALLBACKS": ""}):
            with patch.object(ai_vision.time, "sleep"):
                with patch.object(ai_vision.random, "uniform", return_value=0):
                    with self.assertRaises(ai_vision.GeminiUnavailableError):
                        ai_vision._generate_content_with_fallback(
                            client=client,
                            contents=[],
                            config=None,
                        )

        self.assertEqual(len(models.called_models), 6)


if __name__ == "__main__":
    unittest.main()
