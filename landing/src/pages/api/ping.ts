// Receives Wave's opt-in daily usage report (Wave/Services/UsageReporter.swift) and stores it in
// Workers Analytics Engine, which keeps data for three months. Nothing about the sender is stored:
// no IP address, no user agent, no identifier.
//
// Columns: blob1 version, blob2 features (comma-separated), double1 words, double2 week,
// double3 1 if this is the install's first report that week.
//
// Week-4 retention, from installs that started 5 to 9 weeks ago:
//   SELECT toStartOfInterval(timestamp - toIntervalDay(double2 * 7), INTERVAL '7' DAY) AS started,
//          SUM(IF(double2 = 0, double3 * _sample_interval, 0)) AS installs,
//          SUM(IF(double2 = 4, double3 * _sample_interval, 0)) AS active_week_4
//   FROM wave_usage GROUP BY started ORDER BY started
import type { APIRoute } from "astro";
import { env } from "cloudflare:workers";

export const prerender = false;

const FEATURES = ["dictation", "aiMode", "transform", "autoPolish", "appProfile"];

const isCount = (value: unknown, max: number): value is number =>
  typeof value === "number" && Number.isInteger(value) && value >= 0 && value <= max;

export const POST: APIRoute = async ({ request }) => {
  const body = await request.text();
  if (body.length > 1024) return new Response(null, { status: 413 });

  let report: any;
  try {
    report = JSON.parse(body);
  } catch {
    return new Response(null, { status: 400 });
  }

  const valid =
    typeof report?.version === "string" &&
    /^\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(report.version) &&
    isCount(report.words, 200_000) &&
    isCount(report.week, 1_000) &&
    typeof report.firstThisWeek === "boolean" &&
    Array.isArray(report.features) &&
    report.features.every((feature: unknown) => FEATURES.includes(feature as string));
  if (!valid) return new Response(null, { status: 400 });

  const features = FEATURES.filter((feature) => report.features.includes(feature)).join(",");
  (env as any).USAGE.writeDataPoint({
    indexes: [report.version],
    blobs: [report.version, features],
    doubles: [report.words, report.week, report.firstThisWeek ? 1 : 0],
  });
  return new Response(null, { status: 204 });
};
