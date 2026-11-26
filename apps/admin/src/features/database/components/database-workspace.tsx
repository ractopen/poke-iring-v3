"use client";

import React, { useState } from "react";
import { AlertCircle, Check, Database, Play, Trash2 } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Label } from "@/components/ui/label";
import { Switch } from "@/components/ui/switch";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { ExportTelemetryButton } from "@/features/database/components/export-telemetry-button";
import type { DashboardTelemetry } from "@/lib/admin/v3-store";
import { V3_COLLECTIONS } from "@/lib/contracts/v3_collections";

interface CollectionInspection {
  name: string;
  count: number;
  sampleSeedCount: number;
  sampleDocs: Array<{ id: string; isSeed: boolean }>;
}

interface Props {
  dryRun: boolean;
  initialCollections: CollectionInspection[];
  telemetry: DashboardTelemetry;
}

export function DatabaseWorkspace({
  dryRun,
  initialCollections,
  telemetry,
}: Props) {
  const [collections, setCollections] = useState(initialCollections);
  const [seedConfigAndSeason, setSeedConfigAndSeason] = useState(true);
  const [seedTerritories, setSeedTerritories] = useState(true);
  const [seedQuests, setSeedQuests] = useState(true);
  const [seedDexAndAchievements, setSeedDexAndAchievements] = useState(true);
  const [seedStarterEvents, setSeedStarterEvents] = useState(true);
  const [seedSampleSightingAndStory, setSeedSampleSightingAndStory] =
    useState(false);

  const [busy, setBusy] = useState(false);
  const [resultMsg, setResultMsg] = useState<string | null>(null);

  async function handleSeed() {
    setBusy(true);
    setResultMsg(null);
    try {
      const res = await fetch("/api/admin/seed", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          seedConfigAndSeason,
          seedTerritories,
          seedQuests,
          seedDexAndAchievements,
          seedStarterEvents,
          seedSampleSightingAndStory,
        }),
      });
      const json = (await res.json()) as {
        ok?: boolean;
        dryRun?: boolean;
        written?: Record<string, number>;
        error?: string;
      };
      if (!res.ok || !json.ok) {
        setResultMsg(json.error || "Seed request failed.");
        return;
      }
      setResultMsg(
        `${json.dryRun ? "Dry-Run Preview" : "Seeded"}: ${JSON.stringify(
          json.written ?? {}
        )}`
      );
      if (!json.dryRun && json.written) {
        setCollections((prev) =>
          prev.map((col) => {
            const added = json.written?.[col.name];
            return typeof added === "number"
              ? { ...col, count: Math.max(col.count, added) }
              : col;
          })
        );
      }
    } catch {
      setResultMsg("Network error running baseline seeder.");
    } finally {
      setBusy(false);
    }
  }

  async function handlePurgeSeed(collectionName: string) {
    setResultMsg(null);
    try {
      const res = await fetch("/api/admin/actions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          type: "purge_seed_docs",
          collection: collectionName,
        }),
      });
      const json = (await res.json()) as {
        ok?: boolean;
        dryRun?: boolean;
        purged?: number;
        error?: string;
      };
      if (!res.ok || !json.ok) {
        setResultMsg(json.error || "Purge failed.");
        return;
      }
      const purged = json.purged ?? 0;
      setResultMsg(
        json.dryRun
          ? `Simulated seed purge on ${collectionName}.`
          : `Purged ${purged} seed documents from ${collectionName}.`
      );
      if (!json.dryRun && purged > 0) {
        setCollections((prev) =>
          prev.map((col) =>
            col.name === collectionName
              ? {
                  ...col,
                  count: Math.max(0, col.count - purged),
                  sampleSeedCount: 0,
                }
              : col
          )
        );
      }
    } catch {
      setResultMsg("Network error purging seed docs.");
    }
  }

  return (
    <div className="space-y-6">
      {dryRun && (
        <div className="rounded-xl border border-amber-500/30 bg-amber-500/10 p-4 text-xs text-amber-300">
          <div className="flex items-center gap-2 font-semibold">
            <AlertCircle className="h-4 w-4 shrink-0" />
            Preview Mode
          </div>
          <p className="mt-1 text-neutral-400">
            Firebase Admin credentials are not configured. Seeder actions run in dry-run preview mode.
          </p>
        </div>
      )}

      {resultMsg && (
        <div
          className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 p-4 font-mono text-xs text-emerald-300 flex items-center gap-2"
          role="status"
        >
          <Check className="h-4 w-4 shrink-0" />
          <span>{resultMsg}</span>
        </div>
      )}

      {/* Header */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between border-b border-neutral-800/80 pb-6">
        <div>
          <div className="flex items-center gap-2.5">
            <h1 className="text-2xl font-bold tracking-tight text-neutral-100">
              Database &amp; Dry-Run Center
            </h1>
            <Badge variant="outline" className="font-mono text-[11px]">
              v3_* Collections
            </Badge>
          </div>
          <p className="text-xs text-neutral-400 mt-1">
            Inspect isolated v3_* collections, purge seed records, seed baseline catalogs, and export telemetry.
          </p>
        </div>

        <ExportTelemetryButton telemetry={telemetry} />
      </div>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-12">
        <Card className="lg:col-span-5">
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-sm font-semibold">
              <Play className="h-4 w-4 text-[#FF8C1A]" />
              Baseline Seeder (packages/contracts/catalogs.json)
            </CardTitle>
            <CardDescription>
              Populate canonical v3_* documents without touching v1 or legacy collections.
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="space-y-3">
              <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 px-3 py-2.5">
                <Label htmlFor="seed-config-season" className="text-xs">
                  {V3_COLLECTIONS.appConfig}/global + Season 1
                </Label>
                <Switch
                  id="seed-config-season"
                  checked={seedConfigAndSeason}
                  onCheckedChange={setSeedConfigAndSeason}
                />
              </div>

              <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 px-3 py-2.5">
                <Label htmlFor="seed-territories" className="text-xs">
                  14 PH Territories ({V3_COLLECTIONS.territories})
                </Label>
                <Switch
                  id="seed-territories"
                  checked={seedTerritories}
                  onCheckedChange={setSeedTerritories}
                />
              </div>

              <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 px-3 py-2.5">
                <Label htmlFor="seed-quests" className="text-xs">
                  15 Daily &amp; Weekly Quests ({V3_COLLECTIONS.questPool})
                </Label>
                <Switch
                  id="seed-quests"
                  checked={seedQuests}
                  onCheckedChange={setSeedQuests}
                />
              </div>

              <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 px-3 py-2.5">
                <Label htmlFor="seed-dex" className="text-xs">
                  16 Dex Species + 6 Achievement Tracks
                </Label>
                <Switch
                  id="seed-dex"
                  checked={seedDexAndAchievements}
                  onCheckedChange={setSeedDexAndAchievements}
                />
              </div>

              <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 px-3 py-2.5">
                <Label htmlFor="seed-events" className="text-xs">
                  Starter Events &amp; Cat Care Info Modal
                </Label>
                <Switch
                  id="seed-events"
                  checked={seedStarterEvents}
                  onCheckedChange={setSeedStarterEvents}
                />
              </div>

              <div className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 px-3 py-2.5">
                <Label htmlFor="seed-samples" className="text-xs">
                  Sample Sighting &amp; 24h Story
                </Label>
                <Switch
                  id="seed-samples"
                  checked={seedSampleSightingAndStory}
                  onCheckedChange={setSeedSampleSightingAndStory}
                />
              </div>
            </div>

            <Button
              type="button"
              disabled={busy}
              onClick={handleSeed}
              className="w-full gap-2 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
            >
              <Database className="h-4 w-4" />
              {busy ? "Seeding..." : "Run Baseline Seeder"}
            </Button>
          </CardContent>
        </Card>

        <Card className="lg:col-span-7">
          <CardHeader>
            <CardTitle className="text-sm font-semibold">
              v3_* Collection Inspector
            </CardTitle>
            <CardDescription>
              Live document counts and seed record purge controls per collection.
            </CardDescription>
          </CardHeader>
          <CardContent className="p-0">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Collection</TableHead>
                  <TableHead>Docs</TableHead>
                  <TableHead>Seed Docs</TableHead>
                  <TableHead className="text-right">Action</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {collections.map((col) => (
                  <TableRow key={col.name}>
                    <TableCell className="py-3 font-mono font-semibold text-neutral-200">
                      {col.name}
                    </TableCell>
                    <TableCell className="py-3">
                      <Badge variant={col.count > 0 ? "success" : "secondary"}>
                        {col.count}
                      </Badge>
                    </TableCell>
                    <TableCell className="py-3 font-mono text-neutral-400">
                      {col.sampleSeedCount}
                    </TableCell>
                    <TableCell className="py-3 text-right">
                      <Button
                        type="button"
                        variant="outline"
                        size="sm"
                        onClick={() => void handlePurgeSeed(col.name)}
                        className="h-7 gap-1.5 text-xs"
                      >
                        <Trash2 className="h-3 w-3 text-red-400" />
                        Purge Seed
                      </Button>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}
