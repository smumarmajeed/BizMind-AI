"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.generateSmartNotes = exports.translateText = exports.transcribeAudio = void 0;
const https_1 = require("firebase-functions/v2/https");
const params_1 = require("firebase-functions/params");
const genai_1 = require("@google/genai");
const geminiApiKey = (0, params_1.defineSecret)("GEMINI_API_KEY");
const MODEL = "gemini-2.5-flash";
function requireAuth(uid) {
    if (!uid)
        throw new https_1.HttpsError("unauthenticated", "Sign in required.");
    return uid;
}
exports.transcribeAudio = (0, https_1.onCall)({ secrets: [geminiApiKey], timeoutSeconds: 180, memory: "1GiB" }, async (req) => {
    requireAuth(req.auth?.uid);
    const { audioBase64, mimeType = "audio/mp4", sourceLanguageCode = "auto", durationSeconds = 0 } = req.data ?? {};
    if (!audioBase64)
        throw new https_1.HttpsError("invalid-argument", "audioBase64 is required.");
    const ai = new genai_1.GoogleGenAI({ apiKey: geminiApiKey.value() });
    const prompt = `Transcribe this audio accurately. ` +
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
    const parsed = JSON.parse(resp.text ?? "{}");
    return {
        transcript: parsed.transcript ?? "",
        detectedLanguageCode: parsed.detectedLanguageCode ?? "en",
        durationSeconds,
    };
});
exports.translateText = (0, https_1.onCall)({ secrets: [geminiApiKey], timeoutSeconds: 60 }, async (req) => {
    requireAuth(req.auth?.uid);
    const { text, sourceLanguageCode = "auto", targetLanguageCode = "en" } = req.data ?? {};
    if (!text)
        throw new https_1.HttpsError("invalid-argument", "text is required.");
    const ai = new genai_1.GoogleGenAI({ apiKey: geminiApiKey.value() });
    const resp = await ai.models.generateContent({
        model: MODEL,
        contents: `Translate the following text from ${sourceLanguageCode} to ${targetLanguageCode}. ` +
            `Preserve meaning, tone, and context. Return ONLY the translated text.\n\n${text}`,
    });
    return {
        translatedText: (resp.text ?? "").trim(),
        sourceLanguageCode,
        targetLanguageCode,
    };
});
exports.generateSmartNotes = (0, https_1.onCall)({ secrets: [geminiApiKey], timeoutSeconds: 90 }, async (req) => {
    requireAuth(req.auth?.uid);
    const { transcript, translatedText = "", outputLanguage = "English" } = req.data ?? {};
    if (!transcript)
        throw new https_1.HttpsError("invalid-argument", "transcript is required.");
    const ai = new genai_1.GoogleGenAI({ apiKey: geminiApiKey.value() });
    const prompt = `Create structured study/meeting notes in ${outputLanguage} from this session.\n` +
        `Return ONLY valid JSON with keys: summary (string), topics (string[]), ` +
        `keyPoints (string[]), actionItems (string[]), entities (string[]), markdownNotes (string).\n\n` +
        `Transcript:\n${transcript}\n\nTranslation:\n${translatedText}`;
    const resp = await ai.models.generateContent({
        model: MODEL,
        contents: prompt,
        config: { responseMimeType: "application/json" },
    });
    return JSON.parse(resp.text ?? "{}");
});
