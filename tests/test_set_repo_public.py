import os
import unittest
from unittest.mock import patch

from set_repo_public import set_repository_public


class SetRepositoryPublicTests(unittest.TestCase):
    def test_updates_target_repository_as_public(self):
        with (
            patch.dict(
                os.environ,
                {
                    "SWR_AK": "test-ak",
                    "SWR_SK": "test-sk",
                    "SWR_REGION": "cn-north-4",
                },
            ),
            patch("set_repo_public.SwrClient.new_builder") as new_builder,
        ):
            builder = new_builder.return_value
            builder.with_credentials.return_value = builder
            builder.with_region.return_value = builder
            client = builder.build.return_value

            set_repository_public("test-org", "example-image")

        request = client.update_repo.call_args.args[0]
        self.assertEqual(request.namespace, "test-org")
        self.assertEqual(request.repository, "example-image")
        self.assertTrue(request.body.is_public)
        builder.with_region.assert_called_once()


if __name__ == "__main__":
    unittest.main()
