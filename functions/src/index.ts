import { onCall, HttpsError } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import { GoogleGenAI } from "@google/genai";

const geminiApiKey = defineSecret("GEMINI_API_KEY");
const MODEL = "gemini-2.5-flash";

function requireAuth(uid: string | undefined): string {
  if (!uid) throw new HttpsError("unauthenticated", "Sign in required.");
  return uid;
}

export const transcribeAudio = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 180, memory: "1GiB" },
  async (req) => {
    requireAuth(req.auth?.uid);
    const { audioBase64, mimeType = "audio/mp4", sourceLanguageCode = "auto", durationSeconds = 0 } =
      req.data ?? {};
    if (!audioBase64) throw new HttpsError("invalid-argument", "audioBase64 is required.");

    const ai = new GoogleGenAI({ apiKey: geminiApiKey.value() });
    const prompt =
      `Transcribe this audio accurately. ` +
      (sourceLanguageCode === "auto"
        ? "Auto-detect the spoken language and return its ISO code in detectedLanguageCode."
        : `Source language hint: ${sourceLanguageCode}. Return detectedLanguageCode.`) +
      ` Return ONLY valid JSON: {"transcript":"...","detectedLanguageCode":"..."}`;

    const resp = await ai.models.generateContent({
      model: MODEL,
      contents: [
        { inlineData: { data: audioBase64, mimeType } },
        prompt,
      ],
      config: { responseMimeType: "application/json" },
    });

    const parsed = JSON.parse(resp.text ?? "{}") as {
      transcript?: string;
      detectedLanguageCode?: string;
    };
    return {
      transcript: parsed.transcript ?? "",
      detectedLanguageCode: parsed.detectedLanguageCode ?? "en",
      durationSeconds,
    };
  }
);

export const translateText = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 60 },
  async (req) => {
    requireAuth(req.auth?.uid);
    const { text, sourceLanguageCode = "auto", targetLanguageCode = "en" } = req.data ?? {};
    if (!text) throw new HttpsError("invalid-argument", "text is required.");

    const ai = new GoogleGenAI({ apiKey: geminiApiKey.value() });
    const resp = await ai.models.generateContent({
      model: MODEL,
      contents:
        `Translate the following text from ${sourceLanguageCode} to ${targetLanguageCode}. ` +
        `Preserve meaning, tone, and context. Return ONLY the translated text.\n\n${text}`,
    });

    return {
      translatedText: (resp.text ?? "").trim(),
      sourceLanguageCode,
      targetLanguageCode,
    };
  }
);

export const generateSmartNotes = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 90 },
  async (req) => {
    requireAuth(req.auth?.uid);
    const { transcript, translatedText = "", outputLanguage = "English" } = req.data ?? {};
    if (!transcript) throw new HttpsError("invalid-argument", "transcript is required.");

    const ai = new GoogleGenAI({ apiKey: geminiApiKey.value() });
    const prompt =
      `Create structured study/meeting notes in ${outputLanguage} from this session.\n` +
      `Return ONLY valid JSON with keys: summary (string), topics (string[]), ` +
      `keyPoints (string[]), actionItems (string[]), entities (string[]), markdownNotes (string).\n\n` +
      `Transcript:\n${transcript}\n\nTranslation:\n${translatedText}`;

    const resp = await ai.models.generateContent({
      model: MODEL,
      contents: prompt,
      config: { responseMimeType: "application/json" },
    });

    return JSON.parse(resp.text ?? "{}");
  }
);
