import os
import base64
import html
import requests

GOOGLE_KEY = os.getenv("GOOGLE_API_KEY", "")

SUPPORTED_LANGUAGES = {
    "hi": "Hindi", "mr": "Marathi", "gu": "Gujarati", "pa": "Punjabi",
    "bn": "Bengali", "te": "Telugu", "ta": "Tamil", "kn": "Kannada",
    "ml": "Malayalam", "or": "Odia", "as": "Assamese", "ur": "Urdu",
    "sa": "Sanskrit", "ne": "Nepali", "sd": "Sindhi", "kok": "Konkani",
    "mai": "Maithili", "bho": "Bhojpuri", "raj": "Rajasthani", "doi": "Dogri",
    "mni": "Manipuri", "en": "English",
}

# ── Text Translation ──────────────────────────────────────────
TRANSLATE_URL = "https://translation.googleapis.com/language/translate/v2"

def translate_text(text: str, target_lang: str,
                   source_lang: str = "en") -> dict:
    """
    Translate text to any Indian language.
    Used for: AI responses, disease info, recommendations.
    """
    if not text:
        return {"translated": "", "source": "empty"}

    if source_lang == target_lang:
        return {"translated": text, "source": "no_translation"}

    if not GOOGLE_KEY:
        return {
            "translated": text,
            "source_lang": source_lang,
            "target_lang": target_lang,
            "source": "missing_google_api_key",
        }

    try:
        resp = requests.post(TRANSLATE_URL, params={
            "key": GOOGLE_KEY
        }, json={
            "q":      text,
            "source": source_lang,
            "target": target_lang,
            "format": "text"
        }, timeout=8)

        if resp.status_code == 200:
            translated = (resp.json()["data"]["translations"][0]["translatedText"])
            translated = html.unescape(translated)
            print(f"[TRANSLATE] ✅ {source_lang}→{target_lang}: "
                  f"{text[:30]}... → {translated[:30]}...")
            return {
                "translated": translated,
                "source_lang": source_lang,
                "target_lang": target_lang,
                "source":     "google_translate_live"
            }
    except Exception as e:
        print(f"[TRANSLATE] Error: {e}")

    return {"translated": text, "source": "fallback_original"}


def translate_analysis_result(result: dict,
                               target_lang: str) -> dict:
    """
    Translate ENTIRE analysis result to farmer's language.
    Translates: disease name, symptoms, treatment, actions.
    """
    if target_lang == "en":
        return result

    translated = result.copy()

    # Fields to translate (legacy and current payload styles)
    fields_to_translate = [
        ("pest_result", "disease"),
        ("pest_result", "severity"),
        ("recommendations", "summary"),
        ("disease_detection", "disease"),
        ("disease_detection", "cause"),
        ("plant_health",      "nitrogen_advice"),
        ("plant_health",      "phosphorus_advice"),
        ("plant_health",      "potassium_advice"),
    ]

    for section, field in fields_to_translate:
        if section in translated and field in translated[section]:
            val = translated[section][field]
            if isinstance(val, str) and val:
                translated[section][field] = translate_text(
                    val, target_lang)["translated"]

    # Translate treatment list
    if "disease_detection" in translated:
        treatments = translated["disease_detection"].get(
            "treatment", [])
        translated["disease_detection"]["treatment"] = [
            translate_text(t, target_lang)["translated"]
            for t in treatments
        ]

    # Translate treatment list in list-style disease_detection
    if isinstance(translated.get("disease_detection"), list):
        for det in translated.get("disease_detection", []):
            if isinstance(det, dict):
                for fld in ("label", "severity", "treatment"):
                    if isinstance(det.get(fld), str) and det.get(fld):
                        det[fld] = translate_text(det[fld], target_lang)["translated"]

    # Translate recommendations.actions[]
    if isinstance(translated.get("recommendations"), dict):
        rec = translated.get("recommendations", {})
        actions = rec.get("actions", [])
        if isinstance(actions, list):
            for action in actions:
                if isinstance(action, dict):
                    for fld in ("title", "detail", "timing", "priority"):
                        if isinstance(action.get(fld), str) and action.get(fld):
                            action[fld] = translate_text(action[fld], target_lang)["translated"]

    # Translate action plan
    actions = translated.get("action_plan", [])
    translated["action_plan"] = [
        translate_text(a, target_lang)["translated"]
        for a in actions
    ]

    # Translate common top-level text fields
    for fld in ("summary", "alert_level"):
        if isinstance(translated.get(fld), str) and translated.get(fld):
            translated[fld] = translate_text(translated[fld], target_lang)["translated"]

    translated["language"] = target_lang
    return translated


# ── Text to Speech ────────────────────────────────────────────
TTS_URL = ("https://texttospeech.googleapis.com"
           "/v1/text:synthesize")

VOICE_MAP = {
    "hi": ("hi-IN", "hi-IN-Wavenet-D"),
    "mr": ("mr-IN", "mr-IN-Wavenet-A"),
    "gu": ("gu-IN", "gu-IN-Wavenet-A"),
    "pa": ("pa-IN", "pa-IN-Standard-A"),
    "bn": ("bn-IN", "bn-IN-Wavenet-A"),
    "te": ("te-IN", "te-IN-Wavenet-A"),
    "ta": ("ta-IN", "ta-IN-Wavenet-A"),
    "kn": ("kn-IN", "kn-IN-Wavenet-A"),
    "ml": ("ml-IN", "ml-IN-Wavenet-A"),
    "or": ("or-IN", "or-IN-Standard-A"),
    "as": ("as-IN", "as-IN-Standard-A"),
    "ur": ("ur-IN", "ur-IN-Standard-A"),
    "en": ("en-IN", "en-IN-Wavenet-A"),
}

def text_to_speech(text: str, language: str = "hi") -> dict:
    """
    Convert text to speech audio (MP3 base64).
    Returns base64 audio that Flutter plays directly.
    """
    lang_code, voice_name = VOICE_MAP.get(
        language, ("hi-IN", "hi-IN-Wavenet-D"))

    # Limit text length for TTS
    text_clean = text[:500] if len(text) > 500 else text

    if not GOOGLE_KEY:
        return {"audio_base64": "", "source": "missing_google_api_key"}

    try:
        resp = requests.post(
            TTS_URL,
            params={"key": GOOGLE_KEY},
            json={
                "input": {"text": text_clean},
                "voice": {
                    "languageCode": lang_code,
                    "name":         voice_name,
                    "ssmlGender":   "NEUTRAL"
                },
                "audioConfig": {
                    "audioEncoding": "MP3",
                    "speakingRate":  0.9,
                    "pitch":         0.0,
                }
            },
            timeout=10
        )

        if resp.status_code == 200:
            audio_b64 = resp.json().get("audioContent", "")
            print(f"[TTS] ✅ Generated audio for "
                  f"{language}: {len(audio_b64)} chars")
            return {
                "audio_base64": audio_b64,
                "language":     language,
                "voice":        voice_name,
                "source":       "google_tts_live"
            }
    except Exception as e:
        print(f"[TTS] Error: {e}")

    return {"audio_base64": "", "source": "failed"}


# ── Speech to Text ────────────────────────────────────────────
STT_URL = ("https://speech.googleapis.com"
           "/v1/speech:recognize")

STT_LANG_MAP = {
    "hi": "hi-IN",  "mr": "mr-IN",
    "gu": "gu-IN",  "bn": "bn-IN",
    "te": "te-IN",  "ta": "ta-IN",
    "kn": "kn-IN",  "ml": "ml-IN",
    "pa": "pa-IN",  "or": "or-IN",
    "as": "as-IN",  "ur": "ur-IN",
    "en": "en-IN",
}

def speech_to_text(audio_bytes: bytes,
                   language: str = "hi") -> dict:
    """
    Convert farmer's voice to text.
    audio_bytes: raw audio from Flutter microphone.
    """
    lang_code = STT_LANG_MAP.get(language, "hi-IN")
    audio_b64 = base64.b64encode(audio_bytes).decode("utf-8")

    if not GOOGLE_KEY:
        return {"text": "", "source": "missing_google_api_key"}

    try:
        resp = requests.post(
            STT_URL,
            params={"key": GOOGLE_KEY},
            json={
                "config": {
                    "encoding":        "WEBM_OPUS",
                    "sampleRateHertz": 48000,
                    "languageCode":    lang_code,
                    "model":           "latest_long",
                    "alternativeLanguageCodes": [
                        "hi-IN", "en-IN"  # fallback languages
                    ],
                    "enableAutomaticPunctuation": True,
                },
                "audio": {"content": audio_b64}
            },
            timeout=15
        )

        if resp.status_code == 200:
            results = resp.json().get("results", [])
            if results:
                transcript = (results[0]["alternatives"][0]
                                        ["transcript"])
                confidence = (results[0]["alternatives"][0]
                                        .get("confidence", 0.9))
                print(f"[STT] ✅ '{transcript}' "
                      f"({confidence:.0%})")
                return {
                    "text":       transcript,
                    "confidence": confidence,
                    "language":   language,
                    "source":     "google_stt_live"
                }
    except Exception as e:
        print(f"[STT] Error: {e}")

    return {"text": "", "source": "failed"}


def get_supported_languages() -> dict:
    return SUPPORTED_LANGUAGES.copy()
