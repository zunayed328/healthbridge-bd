"""Small in-memory sliding-window rate limiter.

Counters live in one process. With several container replicas each replica
counts separately, so a shared store (Redis) is needed for a strict limit.
"""

import time
from collections import deque

from fastapi import HTTPException, Request

_MAX_KEYS = 20_000


class SlidingWindowLimiter:
    def __init__(self, limit: int, window_seconds: int):
        self.limit = limit
        self.window_seconds = window_seconds
        self._hits: dict[str, deque[float]] = {}

    def _recent(self, key: str) -> deque[float]:
        hits = self._hits.get(key)
        if hits is None:
            return deque()
        cutoff = time.monotonic() - self.window_seconds
        while hits and hits[0] <= cutoff:
            hits.popleft()
        if not hits:
            self._hits.pop(key, None)
        return hits

    def check(self, key: str) -> None:
        """Raise 429 when the key has used up its allowance."""
        hits = self._recent(key)
        if len(hits) < self.limit:
            return
        retry_after = max(
            1, int(hits[0] + self.window_seconds - time.monotonic()) + 1
        )
        raise HTTPException(
            status_code=429,
            detail=(
                "অনেকবার চেষ্টা হয়েছে; কিছুক্ষণ পর আবার চেষ্টা করুন / "
                "Too many attempts; please try again later"
            ),
            headers={"Retry-After": str(retry_after)},
        )

    def record(self, key: str) -> None:
        if key not in self._hits and len(self._hits) >= _MAX_KEYS:
            for known_key in list(self._hits):
                self._recent(known_key)
            if len(self._hits) >= _MAX_KEYS:
                self._hits.pop(next(iter(self._hits)))
        self._hits.setdefault(key, deque()).append(time.monotonic())

    def hit(self, key: str) -> None:
        self.check(key)
        self.record(key)

    def clear(self, key: str) -> None:
        self._hits.pop(key, None)

    def reset(self) -> None:
        self._hits.clear()


def client_ip(request: Request | None) -> str:
    """Client address as seen by the ingress.

    The ingress appends the address it saw, so only the last entry of
    X-Forwarded-For can be trusted; earlier ones are chosen by the caller.
    """
    if request is None:
        return "local"
    forwarded = request.headers.get("x-forwarded-for", "")
    last = forwarded.split(",")[-1].strip()
    if last:
        return last
    return request.client.host if request.client else "unknown"


# IP limits are generous because many mobile users share one carrier address.
login_failures = SlidingWindowLimiter(limit=8, window_seconds=15 * 60)
login_requests = SlidingWindowLimiter(limit=100, window_seconds=15 * 60)
otp_requests = SlidingWindowLimiter(limit=5, window_seconds=60 * 60)
auth_requests = SlidingWindowLimiter(limit=60, window_seconds=15 * 60)
ai_requests = SlidingWindowLimiter(limit=30, window_seconds=60)
report_requests = SlidingWindowLimiter(limit=20, window_seconds=60 * 60)

ALL_LIMITERS = (
    login_failures,
    login_requests,
    otp_requests,
    auth_requests,
    ai_requests,
    report_requests,
)


def limit_by_ip(limiter: SlidingWindowLimiter):
    async def dependency(request: Request) -> None:
        limiter.hit(client_ip(request))

    return dependency
