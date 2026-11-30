import express from "express";
import cors from "cors";
import OpenAI from "openai";
import "dotenv/config";

const app = express();
app.use(cors());
app.use(express.json({ limit: "1mb" }));

app.get("/", (_req, res) => {
  res.json({ ok: true, service: "MEYA'S AI backend" });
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
    if (!process.env.OPENAI_API_KEY) {
      return res.status(503).json({ error: "AI service is not configured" });
    }

    const client = new OpenAI({ apiKey: process.env.OPENAI_API_KEY });
    const response = await client.responses.create({
      model: process.env.OPENAI_MODEL || "gpt-4o-mini",
      instructions: "You are MEYA'S AI, a helpful voice assistant. Reply clearly and briefly. Reply in Bengali when the user speaks Bengali, and in English when the user speaks English.",
      input: message
    });

    res.json({ answer: response.output_text || "দুঃখিত, উত্তর পাওয়া যায়নি।" });
  } catch (error) {
    console.error("Chat request failed:", error?.message || error);
    res.status(500).json({ error: "AI request failed. Please try again." });
  }
});

const port = process.env.PORT || 10000;
app.listen(port, "0.0.0.0", () => {
  console.log(`MEYA'S AI backend listening on port ${port}`);
});
