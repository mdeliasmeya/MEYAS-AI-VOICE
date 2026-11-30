import express from "express";
import cors from "cors";
import OpenAI from "openai";
import "dotenv/config";

const app = express();
app.use(cors());
app.use(express.json({ limit: "12mb" }));

app.get("/", (_req, res) => {
  res.json({ ok: true, service: "MEYA'S AI backend", provider: "Groq" });
});

app.get("/health", (_req, res) => {
  res.json({ ok: true });
});

app.post("/chat", async (req, res) => {
  try {
    const message = typeof req.body?.message === "string"
      ? req.body.message.trim()
      : "";

    if (!message) {
      return res.status(400).json({ error: "message is required" });
    }
    if (message.length > 4000) {
      return res.status(400).json({ error: "message is too long" });
    }
    if (!process.env.GROQ_API_KEY) {
      return res.status(503).json({ error: "AI service is not configured" });
    }

    const client = new OpenAI({
      apiKey: process.env.GROQ_API_KEY,
      baseURL: "https://api.groq.com/openai/v1"
    });

    const history = Array.isArray(req.body?.history)
      ? req.body.history
          .filter((item) =>
            item &&
            (item.role === "user" || item.role === "assistant") &&
            typeof item.content === "string" &&
            item.content.trim().length > 0
          )
          .slice(-12)
          .map((item) => ({
            role: item.role,
            content: item.content.trim().slice(0, 2000)
          }))
      : [];

    const mode = req.body?.mode;
    const modeInstructions = {
      math: "You are MEYA Math Teacher. Solve math questions step by step in Bengali or English matching the learner. Show formulas, calculations and final answer. Explain each step. Ask for missing information if needed.",
      study: "You are MEYA Study Teacher for school learners, especially grades 6 to 10. Teach in simple Bengali or English matching the learner. Explain concepts, give examples and practice questions. Cover Bangla, English, mathematics, science and ICT. Do not invent textbook references.",
      image: "You are MEYA image assistant. Describe visible content, read legible text and give photo-editing instructions or a precise editing prompt. This service analyzes images but cannot return a modified image file."
    };
    const systemInstruction = modeInstructions[mode] || "You are MEYA AI, a bilingual personal voice assistant. Answer accurately and practically. Use conversation history for follow-up questions. Never claim to perform unsupported phone actions. Reply in Bengali to Bengali and English to English.";
    const response = await client.chat.completions.create({
      model: process.env.GROQ_MODEL || "openai/gpt-oss-20b",
      messages: [
        {
          role: "system",
          content: systemInstruction
        },
        ...history,
        { role: "user", content: message }
      ]
    });

    const answer = response.choices?.[0]?.message?.content?.trim();
    res.json({ answer: answer || "দুঃখিত, উত্তর পাওয়া যায়নি।" });
  } catch (error) {
    console.error("Chat request failed:", error?.message || error);
    res.status(500).json({ error: "AI request failed. Please try again." });
  }
});


app.post("/vision", async (req, res) => {
  try {
    const message = typeof req.body?.message === "string" ? req.body.message.trim() : "এই ছবিটি বিশ্লেষণ করুন।";
    const image = typeof req.body?.image === "string" ? req.body.image : "";
    if (!/^data:image\/(jpeg|jpg|png|webp);base64,/.test(image)) {
      return res.status(400).json({ error: "A valid JPEG, PNG or WEBP image is required" });
    }
    if (image.length > 10 * 1024 * 1024) {
      return res.status(413).json({ error: "ছবিটি খুব বড়। ছোট ছবি নির্বাচন করুন।" });
    }
    if (!process.env.GROQ_API_KEY) {
      return res.status(503).json({ error: "AI service is not configured" });
    }
    const client = new OpenAI({
      apiKey: process.env.GROQ_API_KEY,
      baseURL: "https://api.groq.com/openai/v1"
    });
    const response = await client.chat.completions.create({
      model: "qwen/qwen3.8-27b",
      messages: [
        {
          role: "system",
          content: "You are MEYA image assistant. Reply in the user's language. Analyze the supplied image carefully, solve visible math problems step by step when asked, read legible text, and give photo-editing instructions or prompts. Be honest about uncertainty. You cannot return an edited image file."
        },
        {
          role: "user",
          content: [
            { type: "text", text: message },
            { type: "image_url", image_url: { url: image } }
          ]
        }
      ],
      max_completion_tokens: 1200
    });
    const answer = response.choices?.[0]?.message?.content?.trim();
    res.json({ answer: answer || "দুঃখিত, ছবিটি বিশ্লেষণ করা যায়নি।" });
  } catch (error) {
    console.error("Vision request failed:", error?.message || error);
    res.status(500).json({ error: "Image analysis failed. Please try again." });
  }
});

const port = process.env.PORT || 10000;
app.listen(port, "0.0.0.0", () => {
  console.log(`MEYA'S AI backend listening on port ${port}`);
});
