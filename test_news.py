import json
import tempfile
from pathlib import Path
from unittest.mock import patch

import news


def test_news():
    now = 1800000000
    with patch("news.time.time", return_value=now):
        assert news.refresh_due(None, 0)
        assert not news.refresh_due({"updated": now - 21599}, 0)
        assert news.refresh_due({"updated": now - 21600}, 0)
        assert not news.refresh_due(None, now + 1)

    feed = b"""<rss><channel><item><title>Report</title>
        <link>https://www.bbc.co.uk/news/item</link>
        <pubDate>Fri, 15 Jan 2027 08:00:00 GMT</pubDate></item></channel></rss>"""
    rows = news.parse("BBC", feed, now)
    assert rows and not news.parse("BBC", feed, now + 73 * 3600)
    assert not news.parse("BBC", feed.replace(b"bbc.co.uk", b"bbc.co.uk.invalid"), now)
    atom = b"""<feed xmlns="http://www.w3.org/2005/Atom"><entry>
        <title>Release</title><link href="https://github.com/openai/codex/releases/tag/test"/>
        <updated>2027-01-15T08:00:00Z</updated></entry></feed>"""
    rows += news.parse("Codex", atom, now)
    assert len(rows) == 2
    picks = {"World": [{"headline": "Report", "ids": [0, 0, 1, -1, 50]}]}
    assert news.compile_stories(rows, picks)[0]["articles"] == rows[:1]

    with tempfile.TemporaryDirectory() as directory, patch.object(news, "CACHE", Path(directory) / "brief.json"):
        def sample(source):
            return [r for r in rows if r["source"] == source]

        with (patch.object(news, "fetch", sample), patch.object(news, "edit", side_effect=ValueError),
              patch("sys.stderr")):
            news.refresh()
        previous = news.CACHE.read_bytes()
        assert json.loads(previous)["mode"] == "Feeds"
        with patch.object(news, "fetch", return_value=[]):
            try:
                news.refresh()
            except SystemExit:
                pass
            else:
                raise AssertionError("The refresh accepted an empty feed.")
        assert news.CACHE.read_bytes() == previous


if __name__ == "__main__":
    test_news()
