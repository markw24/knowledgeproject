// Save to KB - Process Item Edge Function
// Handles content scraping, AI analysis, and embedding generation

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ANTHROPIC_API_KEY = Deno.env.get("ANTHROPIC_API_KEY");
const OPENAI_API_KEY = Deno.env.get("OPENAI_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

interface SavedItem {
  id: string;
  source_url?: string;
  source_type: "url" | "screenshot" | "manual";
  raw_text: string;
  title: string;
}

interface AnalysisResult {
  fiveWs: string;
  soWhat: string;
  critique: string;
  concepts: string[];
  exploreNext: string;
}

serve(async (req) => {
  try {
    // Parse request
    const { itemId } = await req.json();

    if (!itemId) {
      return new Response(
        JSON.stringify({ error: "Missing itemId" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // Initialize Supabase client
    const supabase = createClient(SUPABASE_URL!, SUPABASE_SERVICE_KEY!);

    // Fetch item from database
    const { data: item, error: fetchError } = await supabase
      .from("saved_items")
      .select("*")
      .eq("id", itemId)
      .single();

    if (fetchError || !item) {
      return new Response(
        JSON.stringify({ error: "Item not found" }),
        { status: 404, headers: { "Content-Type": "application/json" } }
      );
    }

    // Update status to processing
    await supabase
      .from("saved_items")
      .update({ processing_status: "processing" })
      .eq("id", itemId);

    // Step 1: Scrape content if URL
    let content = item.raw_text;
    let title = item.title;

    if (item.source_type === "url" && item.source_url) {
      try {
        const scrapedContent = await scrapeURL(item.source_url);
        content = scrapedContent.content;
        if (scrapedContent.title) {
          title = scrapedContent.title;
        }
      } catch (error) {
        console.error("Scraping failed:", error);
        // Continue with existing content
      }
    }

    // Step 2: Analyze with Claude
    const analysis = await analyzeWithClaude(title, content);

    // Step 3: Generate embedding
    const embeddingText = `${title} ${analysis.fiveWs} ${analysis.soWhat} ${analysis.critique}`;
    const embedding = await generateEmbedding(embeddingText);

    // Step 4: Update database
    const { error: updateError } = await supabase
      .from("saved_items")
      .update({
        title: title,
        raw_text: content,
        five_ws: analysis.fiveWs,
        so_what: analysis.soWhat,
        critique: analysis.critique,
        concepts: analysis.concepts,
        explore_next: analysis.exploreNext,
        embedding: embedding,
        processing_status: "complete",
        updated_at: new Date().toISOString(),
      })
      .eq("id", itemId);

    if (updateError) {
      throw updateError;
    }

    return new Response(
      JSON.stringify({ success: true, itemId }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Processing error:", error);

    return new Response(
      JSON.stringify({ error: error.message }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});

// Scrape URL using Jina AI Reader
async function scrapeURL(url: string): Promise<{ content: string; title?: string }> {
  const jinaURL = `https://r.jina.ai/${encodeURIComponent(url)}`;

  const response = await fetch(jinaURL, {
    headers: {
      "Accept": "application/json",
    },
  });

  if (!response.ok) {
    throw new Error(`Scraping failed: ${response.status}`);
  }

  const content = await response.text();

  // Extract title from markdown (first # heading)
  const titleMatch = content.match(/^#\s+(.+)$/m);
  const title = titleMatch ? titleMatch[1] : undefined;

  return { content, title };
}

// Analyze content with Claude
async function analyzeWithClaude(
  title: string,
  content: string
): Promise<AnalysisResult> {
  const prompt = `You are analyzing saved content for a reflective knowledge worker. Provide:

1. **The 5Ws** (2-3 sentences max): Who wrote this, what it's about, where/when context, why it exists.

2. **So What?** (2-3 sentences): Why this matters. Connect to broader trends, implications, or the reader's potential growth areas.

3. **Critique** (2-3 sentences): What's missing? Identify potential biases, oversimplifications, conflicts with known data, or questions the author doesn't address. Be specific and constructive.

4. **Key Concepts** (3-5 tags): Atomic, searchable concepts. Use specific terminology, not generic words. Examples: "transformer-architecture", "remote-work-productivity", "dopamine-regulation". Return as comma-separated list.

5. **Explore Further** (1 sentence): One concrete next action - a person to follow, a paper to read, a question to research, or a contrarian source to compare.

Format your response EXACTLY as follows:

5Ws:
[Your 5Ws content here]

So What:
[Your so what content here]

Critique:
[Your critique content here]

Concepts:
[concept-1, concept-2, concept-3, concept-4]

Explore Further:
[Your explore further content here]

Title: ${title}

Content:
${content.slice(0, 10000)}`; // Limit content to ~10k chars

  const response = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": ANTHROPIC_API_KEY!,
      "anthropic-version": "2023-06-01",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model: "claude-3-5-sonnet-20241022",
      max_tokens: 1000,
      messages: [
        {
          role: "user",
          content: prompt,
        },
      ],
    }),
  });

  if (!response.ok) {
    const error = await response.text();
    throw new Error(`Claude API error: ${error}`);
  }

  const data = await response.json();
  const text = data.content[0].text;

  return parseAnalysis(text);
}

// Parse Claude response
function parseAnalysis(text: string): AnalysisResult {
  const sections: any = {
    fiveWs: "",
    soWhat: "",
    critique: "",
    concepts: [],
    exploreNext: "",
  };

  const lines = text.split("\n");
  let currentSection = "";
  let currentContent = "";

  for (const line of lines) {
    const trimmed = line.trim();

    if (
      trimmed.startsWith("5Ws:") ||
      trimmed.includes("**5Ws**") ||
      trimmed.includes("The 5Ws")
    ) {
      if (currentSection) saveSection(currentSection, currentContent);
      currentSection = "fiveWs";
      currentContent = "";
    } else if (trimmed.startsWith("So What:") || trimmed.includes("**So What**")) {
      if (currentSection) saveSection(currentSection, currentContent);
      currentSection = "soWhat";
      currentContent = "";
    } else if (trimmed.startsWith("Critique:") || trimmed.includes("**Critique**")) {
      if (currentSection) saveSection(currentSection, currentContent);
      currentSection = "critique";
      currentContent = "";
    } else if (
      trimmed.startsWith("Concepts:") ||
      trimmed.includes("**Key Concepts**") ||
      trimmed.includes("**Concepts**")
    ) {
      if (currentSection) saveSection(currentSection, currentContent);
      currentSection = "concepts";
      currentContent = "";
    } else if (
      trimmed.startsWith("Explore Further:") ||
      trimmed.includes("**Explore Further**")
    ) {
      if (currentSection) saveSection(currentSection, currentContent);
      currentSection = "exploreNext";
      currentContent = "";
    } else if (trimmed) {
      currentContent += (currentContent ? "\n" : "") + trimmed;
    }
  }

  if (currentSection) saveSection(currentSection, currentContent);

  function saveSection(section: string, content: string) {
    const cleaned = content.trim();
    if (section === "concepts") {
      sections.concepts = cleaned
        .split(",")
        .map((c) => c.trim().replace(/^#/, ""))
        .filter((c) => c);
    } else {
      sections[section] = cleaned;
    }
  }

  return sections;
}

// Generate embedding with OpenAI
async function generateEmbedding(text: string): Promise<number[]> {
  const response = await fetch("https://api.openai.com/v1/embeddings", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${OPENAI_API_KEY}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model: "text-embedding-ada-002",
      input: text.slice(0, 8000), // Limit to ~8k chars
    }),
  });

  if (!response.ok) {
    const error = await response.text();
    throw new Error(`OpenAI API error: ${error}`);
  }

  const data = await response.json();
  return data.data[0].embedding;
}
