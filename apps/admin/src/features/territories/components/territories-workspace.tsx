"use client";

import React, { useState } from "react";
import { AlertCircle, Check, MapPin, Plus, Trash2 } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { V3_COLLECTIONS } from "@/lib/contracts/v3_collections";

interface Props {
  dryRun: boolean;
  initialTerritories: Array<Record<string, unknown>>;
}

export function TerritoriesWorkspace({ dryRun, initialTerritories }: Props) {
  const [territories, setTerritories] = useState(initialTerritories);
  const [docId, setDocId] = useState("");
  const [city, setCity] = useState("");
  const [province, setProvince] = useState("");
  const [region, setRegion] = useState("");
  const [barangaysText, setBarangaysText] = useState("");
  const [statusMsg, setStatusMsg] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  async function handleSave(e: React.FormEvent) {
    e.preventDefault();
    setSaving(true);
    setStatusMsg(null);

    const barangays = barangaysText
      .split(",")
      .map((b) => b.trim())
      .filter(Boolean);

    try {
      const res = await fetch("/api/admin/actions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          type: "upsert_territory",
          docId: docId || undefined,
          city,
          province,
          region,
          barangays,
        }),
      });
      const json = (await res.json()) as {
        ok?: boolean;
        dryRun?: boolean;
        territory?: Record<string, unknown>;
        error?: string;
      };
      if (!res.ok || !json.ok) {
        setStatusMsg(json.error || "Failed to save territory.");
        return;
      }
      if (json.territory) {
        const nextId = String(json.territory.docId);
        setTerritories((prev) => {
          const exists = prev.some((x) => String(x.docId || x.id) === nextId);
          return exists
            ? prev.map((x) =>
                String(x.docId || x.id) === nextId ? json.territory! : x
              )
            : [json.territory!, ...prev];
        });
      }
      setStatusMsg(
        json.dryRun
          ? "Territory validated in preview mode."
          : `Territory saved to ${V3_COLLECTIONS.territories}.`
      );
      setDocId("");
      setCity("");
      setProvince("");
      setRegion("");
      setBarangaysText("");
    } catch {
      setStatusMsg("Network error saving territory.");
    } finally {
      setSaving(false);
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
            Showing baseline PH territories catalog. Connect Firebase Admin to persist live edits.
          </p>
        </div>
      )}

      {statusMsg && (
        <div
          className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 p-4 text-xs text-emerald-300 flex items-center gap-2"
          role="status"
        >
          <Check className="h-4 w-4 shrink-0" />
          <span>{statusMsg}</span>
        </div>
      )}

      {/* Header */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between border-b border-neutral-800/80 pb-6">
        <div>
          <div className="flex items-center gap-2.5">
            <h1 className="text-2xl font-bold tracking-tight text-neutral-100">
              Philippine Territories
            </h1>
            <Badge variant="outline" className="font-mono text-[11px]">
              {V3_COLLECTIONS.territories}
            </Badge>
          </div>
          <p className="text-xs text-neutral-400 mt-1">
            Manage city boundaries and barangay lists used on the mobile onboarding &amp; leaderboard filters.
          </p>
        </div>
        <Badge variant="secondary" className="font-mono">
          {territories.length} cities
        </Badge>
      </div>

      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2 text-sm font-semibold">
            <MapPin className="h-4 w-4 text-[#FF8C1A]" />
            {docId ? `Editing ${docId}` : "Add or Update PH City"}
          </CardTitle>
          <CardDescription>
            Create or update a territory document in {V3_COLLECTIONS.territories}.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={handleSave} className="space-y-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
              <div className="space-y-1.5">
                <Label htmlFor="territory-city">City</Label>
                <Input
                  id="territory-city"
                  type="text"
                  required
                  value={city}
                  onChange={(e) => setCity(e.target.value)}
                  placeholder="Cebu City"
                  className="text-xs"
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="territory-province">Province</Label>
                <Input
                  id="territory-province"
                  type="text"
                  required
                  value={province}
                  onChange={(e) => setProvince(e.target.value)}
                  placeholder="Cebu"
                  className="text-xs"
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="territory-region">Region</Label>
                <Input
                  id="territory-region"
                  type="text"
                  required
                  value={region}
                  onChange={(e) => setRegion(e.target.value)}
                  placeholder="Central Visayas"
                  className="text-xs"
                />
              </div>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="territory-barangays">
                Barangays (comma-separated)
              </Label>
              <textarea
                id="territory-barangays"
                rows={2}
                value={barangaysText}
                onChange={(e) => setBarangaysText(e.target.value)}
                placeholder="Lahug, Banilad, Mabolo"
                className="flex w-full rounded-md border border-neutral-800 bg-neutral-950 px-3 py-2 text-xs text-neutral-100 placeholder:text-neutral-500 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-neutral-400"
              />
            </div>

            <div className="flex gap-2">
              <Button
                type="submit"
                disabled={saving}
                size="sm"
                className="gap-1.5 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
              >
                <Plus className="h-3.5 w-3.5" />
                {saving ? "Saving..." : "Save Territory"}
              </Button>
              {docId && (
                <Button
                  type="button"
                  variant="outline"
                  size="sm"
                  onClick={() => {
                    setDocId("");
                    setCity("");
                    setProvince("");
                    setRegion("");
                    setBarangaysText("");
                  }}
                >
                  Cancel Edit
                </Button>
              )}
            </div>
          </form>
        </CardContent>
      </Card>

      <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
        {territories.map((t) => {
          const tid = String(t.docId || t.id || "");
          const barangays = Array.isArray(t.barangays)
            ? (t.barangays as unknown[]).map(String)
            : [];
          return (
            <Card key={tid}>
              <CardHeader className="pb-3">
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <div className="flex items-center gap-2">
                      <CardTitle className="text-sm font-semibold">
                        {String(t.city || "")}
                      </CardTitle>
                      <Badge variant="secondary" className="text-[10px]">
                        {barangays.length} barangays
                      </Badge>
                    </div>
                    <CardDescription className="mt-1">
                      {String(t.province || "")} | {String(t.region || "")}
                    </CardDescription>
                  </div>
                  <div className="flex gap-1.5">
                    <Button
                      type="button"
                      variant="outline"
                      size="sm"
                      className="h-7 text-xs"
                      onClick={() => {
                        setDocId(tid);
                        setCity(String(t.city || ""));
                        setProvince(String(t.province || ""));
                        setRegion(String(t.region || ""));
                        setBarangaysText(barangays.join(", "));
                      }}
                    >
                      Edit
                    </Button>
                    <Button
                      type="button"
                      variant="destructive"
                      size="sm"
                      className="h-7 px-2"
                      onClick={async () => {
                        const res = await fetch("/api/admin/actions", {
                          method: "POST",
                          headers: { "Content-Type": "application/json" },
                          body: JSON.stringify({
                            type: "delete_territory",
                            id: tid,
                          }),
                        });
                        if (res.ok) {
                          setTerritories((prev) =>
                            prev.filter(
                              (x) => String(x.docId || x.id) !== tid
                            )
                          );
                        }
                      }}
                    >
                      <Trash2 className="h-3.5 w-3.5" />
                    </Button>
                  </div>
                </div>
              </CardHeader>
              <CardContent>
                <div className="flex flex-wrap gap-1.5">
                  {barangays.map((b) => (
                    <Badge
                      key={b}
                      variant="outline"
                      className="text-[11px] font-normal text-neutral-300"
                    >
                      {b}
                    </Badge>
                  ))}
                </div>
              </CardContent>
            </Card>
          );
        })}
      </div>
    </div>
  );
}
