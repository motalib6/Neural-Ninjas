import os
import requests

YOUTUBE_KEY = os.getenv("GOOGLE_API_KEY", "")
YOUTUBE_URL = "https://www.googleapis.com/youtube/v3/search"

LANGUAGE_REGION = {
    "hi": ("hi", "IN"),  "mr": ("mr", "IN"),
    "gu": ("gu", "IN"),  "pa": ("pa", "IN"),
    "bn": ("bn", "IN"),  "te": ("te", "IN"),
    "ta": ("ta", "IN"),  "kn": ("kn", "IN"),
    "ml": ("ml", "IN"),  "or": ("or", "IN"),
    "en": ("en", "IN"),
}

def get_disease_videos(disease: str, crop: str,
                       language: str = "hi",
                       max_results: int = 5) -> dict:
    """
    Search YouTube for disease treatment videos.
    Returns 5 best videos with thumbnail + title.
    """
    lang_code, region = LANGUAGE_REGION.get(
        language, ("hi", "IN"))

    # Build search query
    query = f"{disease} {crop} treatment solution {lang_code}"

    if not YOUTUBE_KEY:
        return _demo_videos(disease, crop)

    try:
        resp = requests.get(YOUTUBE_URL, params={
            "key":          YOUTUBE_KEY,
            "q":            query,
            "part":         "snippet",
            "maxResults":   max_results,
            "type":         "video",
            "relevanceLanguage": lang_code,
            "regionCode":   region,
            "videoDuration": "medium",  # 4-20 minutes
            "order":        "relevance",
        }, timeout=10)

        if resp.status_code == 200:
            items = resp.json().get("items", [])

            videos = []
            for item in items:
                vid_id  = item["id"]["videoId"]
                snippet = item["snippet"]
                videos.append({
                    "video_id":    vid_id,
                    "title":       snippet["title"],
                    "channel":     snippet["channelTitle"],
                    "description": snippet["description"][:100],
                    "thumbnail":   snippet["thumbnails"]
                                          ["medium"]["url"],
                    "published":   snippet["publishedAt"][:10],
                    "url": f"https://youtube.com/watch?v={vid_id}",
                })

            print(f"[YOUTUBE] ✅ Found {len(videos)} videos "
                  f"for: {query}")
            return {
                "disease":  disease,
                "crop":     crop,
                "language": language,
                "query":    query,
                "videos":   videos,
                "source":   "youtube_live"
            }

    except Exception as e:
        print(f"[YOUTUBE] Error: {e}")

    return _demo_videos(disease, crop)


def _demo_videos(disease, crop) -> dict:
    return {
        "disease":  disease,
        "crop":     crop,
        "videos": [
            {
                "video_id":  "dQw4w9WgXcQ",
                "title":     f"{disease} in {crop} — How to treat",
                "channel":   "Krishi Jagran",
                "thumbnail": "https://img.youtube.com/vi/"
                              "dQw4w9WgXcQ/mqdefault.jpg",
                "url": "https://youtube.com/watch?v=dQw4w9WgXcQ",
            }
        ],
        "source": "demo"
    }
