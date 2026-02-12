// Save to KB - Generate Weekly Digest Edge Function
// Analyzes saved items from the past week to identify themes and contradictions

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ANTHROPIC_API_KEY = Deno.env.get("ANTHROPIC_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

interface SavedItem {
  id: string;
  title: string;
  concepts: string[];
  five_ws?: string;
  so_what?: string;
  timestamp: string;
}

serve(async (req) => {
  try {
    const { userId } = await req.json();

    if (!userId) {
      return new Response(
        JSON.stringify({ error: "Missing userId" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // Initialize Supabase client
    const supabase = createClient(SUPABASE_URL!, SUPABASE_SERVICE_KEY!);

    // Fetch items from past week
    const weekAgo = new Date();
    weekAgo.setDate(weekAgo.getDate() - 7);

    const { data: items, error: fetchError } = await supabase
      .from("saved_items")
      .select("id, title, concepts, five_ws, so_what, timestamp")
      .eq("user_id", userId)
      .eq("processing_status", "complete")
      .gte("timestamp", weekAgo.toISOString())
      .order("timestamp", { ascending: false });

    if (fetchError) {
      throw fetchError;
    }

    if (!items || items.length < 3) {
      return new Response(
        JSON.stringify({ error: "Not enough items for digest (minimum 3)" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // Generate digest
    const digest = await generateDigest(items);

    return new Response(JSON.stringify(digest), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (error) {
    console.error("Digest generation error:", error);

    return new Response(
      JSON.stringify({ error: error.message }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});

async function generateDigest(items: SavedItem[]) {
  // Prepare items summary
  const itemsSummary = items
    .map(
      (item, index) => `
Item ${index + 1}:
Title: ${item.title}
Concepts: ${item.concepts.join(", ")}
Summary: ${item.so_what || item.five_ws || "No summary available"}
  `.trim()
    )
    .join("\n\n");

  const prompt = `You are analyzing a user's saved items from the past week to identify themes and connections.

Identify:
1. 2-3 major themes that emerged (with supporting item numbers)
2. Any contradictions or opposing viewpoints between saved items
3. Interesting cross-connections between seemingly unrelated items

Be concise and insightful. Focus on helping the user see patterns they might have missed.

Provide your analysis in this format:

THEMES:
Theme 1: [Title]
[Description]
Items: [1, 3, 5]

Theme 2: [Title]
[Description]
Items: [2, 4]

CONTRADICTIONS:
Item 1 vs Item 3: [Description of contradiction]

Saved Items:
${itemsSummary}`;

  const response = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": ANTHROPIC_API_KEY!,
      "anthropic-version": "2023-06-01",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model: "claude-3-5-sonnet-20241022",
      max_tokens: 1500,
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
  const analysis = data.content[0].text;

  // Parse themes and contradictions
  const themes = parseThemes(analysis, items);
  const contradictions = parseContradictions(analysis, items);

  return {
    themes,
    contradictions,
    weekStart: new Date(
      Math.min(...items.map((i) => new Date(i.timestamp).getTime()))
    ).toISOString(),
    weekEnd: new Date(
      Math.max(...items.map((i) => new Date(i.timestamp).getTime()))
    ).toISOString(),
  };
}

function parseThemes(analysis: string, items: SavedItem[]) {
  const themes: any[] = [];
  const themeRegex = /Theme \d+: (.+)\n(.+)\nItems: \[(.+)\]/g;

  let match;
  while ((match = themeRegex.exec(analysis)) !== null) {
    const title = match[1].trim();
    const description = match[2].trim();
    const itemNumbers = match[3].split(",").map((n) => parseInt(n.trim()) - 1);
    const relatedItemIds = itemNumbers
      .filter((n) => n >= 0 && n < items.length)
      .map((n) => items[n].id);

    themes.push({
      title,
      description,
      relatedItemIds,
    });
  }

  return themes;
}

function parseContradictions(analysis: string, items: SavedItem[]) {
  const contradictions: any[] = [];
  const contradictionRegex = /Item (\d+) vs Item (\d+): (.+)/g;

  let match;
  while ((match = contradictionRegex.exec(analysis)) !== null) {
    const item1Index = parseInt(match[1]) - 1;
    const item2Index = parseInt(match[2]) - 1;
    const description = match[3].trim();

    if (item1Index >= 0 && item1Index < items.length &&
        item2Index >= 0 && item2Index < items.length) {
      contradictions.push({
        item1: items[item1Index].id,
        item2: items[item2Index].id,
        description,
      });
    }
  }

  return contradictions;
}
