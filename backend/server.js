import express from "express";
import cors from "cors";
import OpenAI from "openai";
import "dotenv/config";

const app = express();
app.use(cors());
app.use(express.json({ limit: "1mb" }));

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

    const response = await client.chat.completions.create({
      model: process.env.GROQ_MODEL || "openai/gpt-oss-20b",
      messages: [
        {
          role: "system",
          content: `You are MEYA'S AI, a capable bilingual personal voice assistant.
Understand the user's intent before answering. Give accurate, practical, step-by-step help.
Reply in natural Bengali when the user writes or speaks Bengali; reply in English when they use English.
Use the conversation history to understand references such as "এটা", "আগের কথা", and follow-up questions.
Never claim to have performed an action on the phone unless the app actually supports and confirms it.
If you are unsure or lack current information, say so clearly. Keep voice replies concise unless detail is requested.
The user may ask about construction, learning, technology, daily tasks, and general knowledge.`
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

const port = process.env.PORT || 10000;
app.listen(port, "0.0.0.0", () => {
  console.log(`MEYA'S AI backend listening on port ${port}`);
});
