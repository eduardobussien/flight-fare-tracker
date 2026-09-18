"use client";

/**
 * A compact price-trend line for one route (Phase 2). Client Component because
 * Recharts needs the browser to measure and render. It's fed serializable
 * `PricePoint[]` from the server (the dashboard reads them from SQLite); it
 * does no data access itself.
 */
import {
  Line,
  LineChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import type { PricePoint } from "@/lib/types";

function fmtPrice(price: number, currency: string): string {
  try {
    return new Intl.NumberFormat("en-US", {
      style: "currency",
      currency,
      maximumFractionDigits: 0,
    }).format(price);
  } catch {
    return `${price} ${currency}`;
  }
}

function fmtDate(iso: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleDateString("en-US", { month: "short", day: "numeric" });
}

export default function PriceTrendSparkline({
  data,
  currency,
}: {
  data: PricePoint[];
  currency: string;
}) {
  if (data.length < 2) {
    return (
      <div className="text-[11px] text-black/40 dark:text-white/40">
        Not enough history yet for a trend.
      </div>
    );
  }

  return (
    <ResponsiveContainer width="100%" height={52}>
      <LineChart data={data} margin={{ top: 4, right: 4, bottom: 0, left: 4 }}>
        <XAxis dataKey="fetchedAt" hide />
        <YAxis hide domain={["dataMin - 15", "dataMax + 15"]} />
        <Tooltip
          formatter={(value) => [fmtPrice(Number(value), currency), "Cheapest"]}
          labelFormatter={(label) => fmtDate(String(label))}
          contentStyle={{
            fontSize: 12,
            borderRadius: 8,
            border: "1px solid rgba(0,0,0,0.1)",
            padding: "4px 8px",
          }}
        />
        <Line
          type="monotone"
          dataKey="price"
          stroke="#10b981"
          strokeWidth={2}
          dot={false}
          isAnimationActive={false}
        />
      </LineChart>
    </ResponsiveContainer>
  );
}
