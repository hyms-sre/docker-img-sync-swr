#!/usr/bin/env python3
import os
import sys

from huaweicloudsdkcore.auth.credentials import BasicCredentials
from huaweicloudsdkswr.v2 import SwrClient, UpdateRepoRequest, UpdateRepoRequestBody
from huaweicloudsdkswr.v2.region.swr_region import SwrRegion


def set_repository_public(namespace: str, repository: str) -> None:
    credentials = BasicCredentials(os.environ["SWR_AK"], os.environ["SWR_SK"])
    client = (
        SwrClient.new_builder()
        .with_credentials(credentials)
        .with_region(SwrRegion.value_of(os.environ["SWR_REGION"]))
        .build()
    )

    request = UpdateRepoRequest()
    request.namespace = namespace
    request.repository = repository
    request.body = UpdateRepoRequestBody(is_public=True)
    client.update_repo(request)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: set_repo_public.py <namespace> <repository>")
    set_repository_public(sys.argv[1], sys.argv[2])
    print(f"Repository is public: {sys.argv[1]}/{sys.argv[2]}")
