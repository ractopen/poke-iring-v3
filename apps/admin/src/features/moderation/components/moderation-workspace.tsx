"use client";

import React, { useState } from "react";
import {
  AlertCircle,
  Ban,
  Check,
  CheckCircle2,
  ClipboardList,
  Flag,
  Plus,
  RotateCcw,
  ScrollText,
  Sparkles,
  Trash2,
} from "lucide-react";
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
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { V3_COLLECTIONS } from "@/lib/contracts/v3_collections";

interface Props {
  dryRun: boolean;
  initialData: {
    flags: Array<Record<string, unknown>>;
    sightings: Array<Record<string, unknown>>;
    stories: Array<Record<string, unknown>>;
    users: Array<Record<string, unknown>>;
    quests: Array<Record<string, unknown>>;
    seasons: Array<Record<string, unknown>>;
    logs: Array<Record<string, unknown>>;
  };
}

export function ModerationWorkspace({ dryRun, initialData }: Props) {
  const [flags, setFlags] = useState(initialData.flags);
  const [sightings, setSightings] = useState(initialData.sightings);
  const [stories, setStories] = useState(initialData.stories);
  const [users, setUsers] = useState(initialData.users);
  const [quests, setQuests] = useState(initialData.quests);
  const [seasons, setSeasons] = useState(initialData.seasons);
  const [logs] = useState(initialData.logs);
  const [statusMessage, setStatusMessage] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const [newQuestTitle, setNewQuestTitle] = useState("");
  const [newQuestDesc, setNewQuestDesc] = useState("");
  const [newQuestCategory, setNewQuestCategory] = useState<"daily" | "weekly">(
    "daily"
  );
  const [newQuestPoints, setNewQuestPoints] = useState(50);

  const [newSeasonTitle, setNewSeasonTitle] = useState("");
  const [newSeasonNumber, setNewSeasonNumber] = useState(2);

  async function runAction(payload: Record<string, unknown>, busyKey: string) {
    setBusyId(busyKey);
    setStatusMessage(null);
    try {
      const res = await fetch("/api/admin/actions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });
      const json = (await res.json()) as {
        ok?: boolean;
        error?: string;
        dryRun?: boolean;
        quest?: Record<string, unknown>;
        season?: Record<string, unknown>;
      };
      if (!res.ok || !json.ok) {
        setStatusMessage(json.error || "Action failed.");
        return null;
      }
      setStatusMessage(
        json.dryRun
          ? "Simulated in preview mode."
          : "Action applied to v3_* Firestore."
      );
      return json;
    } catch {
      setStatusMessage("Network error while executing action.");
      return null;
    } finally {
      setBusyId(null);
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
            Firebase Admin credentials are not configured. Moderation mutations simulate in preview mode.
          </p>
        </div>
      )}

      {statusMessage && (
        <div
          className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 p-4 text-xs text-emerald-300 flex items-center gap-2"
          role="status"
        >
          <Check className="h-4 w-4 shrink-0" />
          <span>{statusMessage}</span>
        </div>
      )}

      {/* Header */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between border-b border-neutral-800/80 pb-6">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-neutral-100">
            Quests &amp; Moderation
          </h1>
          <p className="text-xs text-neutral-400 mt-1">
            Resolve moderation flags, remove sightings/stories, manage explorer accounts, quest pool, seasons, and audit logs.
          </p>
        </div>
      </div>

      <Tabs defaultValue="flags" className="space-y-6">
        <TabsList className="flex-wrap h-auto gap-1">
          <TabsTrigger value="flags">
            Flags ({flags.length})
          </TabsTrigger>
          <TabsTrigger value="sightings">
            Sightings ({sightings.length})
          </TabsTrigger>
          <TabsTrigger value="stories">
            24h Stories ({stories.length})
          </TabsTrigger>
          <TabsTrigger value="users">
            Explorers ({users.length})
          </TabsTrigger>
          <TabsTrigger value="quests">
            Quest Pool ({quests.length})
          </TabsTrigger>
          <TabsTrigger value="seasons">
            Seasons ({seasons.length})
          </TabsTrigger>
          <TabsTrigger value="logs">
            Audit Trail ({logs.length})
          </TabsTrigger>
        </TabsList>

        <TabsContent value="flags">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-sm font-semibold">
                <Flag className="h-4 w-4 text-[#FF8C1A]" />
                {V3_COLLECTIONS.moderationFlags} Queue
              </CardTitle>
              <CardDescription>
                Review and resolve community-reported flags.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3">
              {flags.length === 0 ? (
                <p className="text-xs text-neutral-500">
                  No moderation flags queued.
                </p>
              ) : (
                flags.map((f) => {
                  const id = String(f.id || "");
                  const status = String(f.status || "open");
                  return (
                    <div
                      key={id}
                      className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-neutral-800 bg-neutral-950/60 p-4"
                    >
                      <div className="space-y-1">
                        <div className="flex items-center gap-2">
                          <span className="font-mono text-xs font-semibold text-neutral-200">
                            {id}
                          </span>
                          <Badge
                            variant={
                              status === "open" ? "destructive" : "success"
                            }
                          >
                            {status}
                          </Badge>
                        </div>
                        <p className="text-xs font-medium text-neutral-200">
                          {String(f.reason || "Community report")}
                        </p>
                        <p className="text-[11px] text-neutral-400">
                          Target sighting: {String(f.sightingId || "n/a")} |
                          Reporter: {String(f.reporterId || "n/a")}
                        </p>
                      </div>
                      <div className="flex gap-2">
                        <Button
                          variant="outline"
                          size="sm"
                          disabled={busyId === id}
                          onClick={async () => {
                            const ok = await runAction(
                              {
                                type: "resolve_flag",
                                id,
                                status: "dismissed",
                              },
                              id
                            );
                            if (ok) {
                              setFlags((prev) =>
                                prev.map((x) =>
                                  String(x.id) === id
                                    ? { ...x, status: "dismissed" }
                                    : x
                                )
                              );
                            }
                          }}
                        >
                          Dismiss
                        </Button>
                        <Button
                          size="sm"
                          disabled={busyId === id}
                          className="gap-1.5 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
                          onClick={async () => {
                            const ok = await runAction(
                              { type: "resolve_flag", id, status: "resolved" },
                              id
                            );
                            if (ok) {
                              setFlags((prev) =>
                                prev.map((x) =>
                                  String(x.id) === id
                                    ? { ...x, status: "resolved" }
                                    : x
                                )
                              );
                            }
                          }}
                        >
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          Resolve
                        </Button>
                      </div>
                    </div>
                  );
                })
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="sightings">
          <Card>
            <CardHeader>
              <CardTitle className="text-sm font-semibold">
                {V3_COLLECTIONS.sightings}
              </CardTitle>
              <CardDescription>
                Deleting a sighting removes it from both {V3_COLLECTIONS.sightings} and {V3_COLLECTIONS.liveSightings}.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3">
              {sightings.length === 0 ? (
                <p className="text-xs text-neutral-500">
                  No sightings found in {V3_COLLECTIONS.sightings}.
                </p>
              ) : (
                sightings.map((s) => {
                  const id = String(s.id || "");
                  return (
                    <div
                      key={id}
                      className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-neutral-800 bg-neutral-950/60 p-4"
                    >
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="text-sm font-semibold text-neutral-100">
                            {String(s.breed || "Unknown Cat")}
                          </span>
                          <Badge variant="outline">
                            {String(s.rarity || "common")}
                          </Badge>
                          <Badge variant="secondary">
                            Boops: {Number(s.boopsCount ?? 0)}
                          </Badge>
                        </div>
                        <p className="mt-1 text-[11px] text-neutral-400">
                          ID: {id} | Explorer:{" "}
                          {String(
                            s.ownerName || s.username || s.userId || "unknown"
                          )}{" "}
                          | {String(s.barangay || "")}
                        </p>
                      </div>
                      <Button
                        variant="destructive"
                        size="sm"
                        disabled={busyId === id}
                        className="gap-1.5"
                        onClick={async () => {
                          const ok = await runAction(
                            {
                              type: "delete_sighting",
                              id,
                              reason: "Moderator removal",
                            },
                            id
                          );
                          if (ok) {
                            setSightings((prev) =>
                              prev.filter((x) => String(x.id) !== id)
                            );
                          }
                        }}
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                        Delete Sighting
                      </Button>
                    </div>
                  );
                })
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="stories">
          <Card>
            <CardHeader>
              <CardTitle className="text-sm font-semibold">
                {V3_COLLECTIONS.stories} Review
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              {stories.length === 0 ? (
                <p className="text-xs text-neutral-500">
                  No stories found in {V3_COLLECTIONS.stories}.
                </p>
              ) : (
                stories.map((st) => {
                  const id = String(st.id || "");
                  return (
                    <div
                      key={id}
                      className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-neutral-800 bg-neutral-950/60 p-4"
                    >
                      <div>
                        <div className="text-sm font-semibold text-neutral-100">
                          {String(st.username || st.userId || "Explorer")}
                        </div>
                        <p className="text-xs text-neutral-300">
                          {String(st.caption || "No caption")}
                        </p>
                        <p className="text-[11px] text-neutral-500">
                          Boops: {Number(st.boops ?? 0)} | ID: {id}
                        </p>
                      </div>
                      <Button
                        variant="destructive"
                        size="sm"
                        disabled={busyId === id}
                        className="gap-1.5"
                        onClick={async () => {
                          const ok = await runAction(
                            {
                              type: "delete_story",
                              id,
                              reason: "Moderator removal",
                            },
                            id
                          );
                          if (ok) {
                            setStories((prev) =>
                              prev.filter((x) => String(x.id) !== id)
                            );
                          }
                        }}
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                        Remove Story
                      </Button>
                    </div>
                  );
                })
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="users">
          <Card>
            <CardHeader>
              <CardTitle className="text-sm font-semibold">
                {V3_COLLECTIONS.users} Account Controls
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              {users.length === 0 ? (
                <p className="text-xs text-neutral-500">
                  No explorer accounts found in {V3_COLLECTIONS.users}.
                </p>
              ) : (
                users.map((u) => {
                  const uid = String(u.id || u.uid || "");
                  const status = String(u.status || "active");
                  return (
                    <div
                      key={uid}
                      className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-neutral-800 bg-neutral-950/60 p-4"
                    >
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="text-sm font-semibold text-neutral-100">
                            {String(u.displayName || u.username || uid)}
                          </span>
                          <Badge
                            variant={
                              status === "active"
                                ? "success"
                                : status === "banned"
                                  ? "destructive"
                                  : "warning"
                            }
                          >
                            {status}
                          </Badge>
                        </div>
                        <p className="mt-1 text-[11px] text-neutral-400">
                          {String(u.email || "")} | Points:{" "}
                          {Number(u.totalPawPoints ?? 0)}
                        </p>
                      </div>
                      <div className="flex flex-wrap gap-2">
                        <Button
                          variant="outline"
                          size="sm"
                          disabled={busyId === uid}
                          onClick={async () => {
                            const ok = await runAction(
                              {
                                type: "set_user_status",
                                uid,
                                status: "suspended",
                                suspendDays: 7,
                                reason: "7-day moderation suspension",
                              },
                              uid
                            );
                            if (ok) {
                              setUsers((prev) =>
                                prev.map((x) =>
                                  String(x.id || x.uid) === uid
                                    ? { ...x, status: "suspended" }
                                    : x
                                )
                              );
                            }
                          }}
                        >
                          Suspend 7d
                        </Button>
                        <Button
                          variant="destructive"
                          size="sm"
                          disabled={busyId === uid}
                          className="gap-1.5"
                          onClick={async () => {
                            const ok = await runAction(
                              {
                                type: "set_user_status",
                                uid,
                                status: "banned",
                                reason: "Account banned by admin",
                              },
                              uid
                            );
                            if (ok) {
                              setUsers((prev) =>
                                prev.map((x) =>
                                  String(x.id || x.uid) === uid
                                    ? { ...x, status: "banned" }
                                    : x
                                )
                              );
                            }
                          }}
                        >
                          <Ban className="h-3.5 w-3.5" />
                          Ban
                        </Button>
                        <Button
                          size="sm"
                          disabled={busyId === uid}
                          className="gap-1.5 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
                          onClick={async () => {
                            const ok = await runAction(
                              {
                                type: "set_user_status",
                                uid,
                                status: "active",
                              },
                              uid
                            );
                            if (ok) {
                              setUsers((prev) =>
                                prev.map((x) =>
                                  String(x.id || x.uid) === uid
                                    ? { ...x, status: "active" }
                                    : x
                                )
                              );
                            }
                          }}
                        >
                          <RotateCcw className="h-3.5 w-3.5" />
                          Restore
                        </Button>
                      </div>
                    </div>
                  );
                })
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="quests" className="space-y-5">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-sm font-semibold">
                <ClipboardList className="h-4 w-4 text-[#FF8C1A]" />
                Add Quest to {V3_COLLECTIONS.questPool}
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="quest-title">Quest Title</Label>
                  <Input
                    id="quest-title"
                    type="text"
                    value={newQuestTitle}
                    onChange={(e) => setNewQuestTitle(e.target.value)}
                    placeholder="Quest title"
                  />
                </div>
                <div className="flex gap-2 items-end">
                  <div className="flex-1 space-y-1.5">
                    <Label htmlFor="quest-category">Category</Label>
                    <select
                      id="quest-category"
                      value={newQuestCategory}
                      onChange={(e) =>
                        setNewQuestCategory(
                          e.target.value === "weekly" ? "weekly" : "daily"
                        )
                      }
                      className="flex h-9 w-full rounded-md border border-neutral-800 bg-neutral-950 px-3 py-1 text-xs text-neutral-100"
                    >
                      <option value="daily">Daily</option>
                      <option value="weekly">Weekly</option>
                    </select>
                  </div>
                  <div className="w-28 space-y-1.5">
                    <Label htmlFor="quest-points">Points</Label>
                    <Input
                      id="quest-points"
                      type="number"
                      min={10}
                      max={1000}
                      value={newQuestPoints}
                      onChange={(e) =>
                        setNewQuestPoints(Number(e.target.value))
                      }
                    />
                  </div>
                </div>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="quest-desc">Description</Label>
                <Input
                  id="quest-desc"
                  type="text"
                  value={newQuestDesc}
                  onChange={(e) => setNewQuestDesc(e.target.value)}
                  placeholder="Quest description"
                />
              </div>
              <Button
                size="sm"
                disabled={busyId === "new-quest"}
                className="gap-1.5 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
                onClick={async () => {
                  const res = await runAction(
                    {
                      type: "upsert_quest",
                      payload: {
                        title: newQuestTitle,
                        description: newQuestDesc,
                        category: newQuestCategory,
                        rewardPawPoints: newQuestPoints,
                      },
                    },
                    "new-quest"
                  );
                  if (res?.quest) {
                    setQuests((prev) => [res.quest!, ...prev]);
                    setNewQuestTitle("");
                    setNewQuestDesc("");
                  }
                }}
              >
                <Plus className="h-3.5 w-3.5" />
                Save Quest
              </Button>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle className="text-sm font-semibold">
                Active Quest Pool
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-2.5">
              {quests.map((q) => {
                const id = String(q.id || "");
                return (
                  <div
                    key={id}
                    className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-neutral-800 bg-neutral-950/60 p-3.5"
                  >
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="text-sm font-semibold text-neutral-100">
                          {String(q.title || "")}
                        </span>
                        <Badge variant="outline">
                          {String(q.category || "daily")}
                        </Badge>
                        <Badge variant="secondary">
                          +{Number(q.rewardPawPoints ?? 0)} pts
                        </Badge>
                      </div>
                      <p className="mt-1 text-xs text-neutral-400">
                        {String(q.description || "")}
                      </p>
                    </div>
                    <Button
                      variant="destructive"
                      size="sm"
                      disabled={busyId === id}
                      className="gap-1.5"
                      onClick={async () => {
                        const ok = await runAction(
                          { type: "delete_quest", id },
                          id
                        );
                        if (ok) {
                          setQuests((prev) =>
                            prev.filter((x) => String(x.id) !== id)
                          );
                        }
                      }}
                    >
                      <Trash2 className="h-3.5 w-3.5" />
                      Delete
                    </Button>
                  </div>
                );
              })}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="seasons" className="space-y-5">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-sm font-semibold">
                <Sparkles className="h-4 w-4 text-[#FF8C1A]" />
                Launch or Update Season ({V3_COLLECTIONS.seasons})
              </CardTitle>
            </CardHeader>
            <CardContent className="flex flex-wrap gap-3">
              <Input
                type="number"
                min={1}
                value={newSeasonNumber}
                onChange={(e) => setNewSeasonNumber(Number(e.target.value))}
                className="w-24"
              />
              <Input
                type="text"
                value={newSeasonTitle}
                onChange={(e) => setNewSeasonTitle(e.target.value)}
                placeholder="Season 2: Sakura Strays"
                className="flex-1 min-w-[200px]"
              />
              <Button
                size="sm"
                disabled={busyId === "new-season"}
                className="bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
                onClick={async () => {
                  const res = await runAction(
                    {
                      type: "upsert_season",
                      payload: {
                        id: `season_${newSeasonNumber}`,
                        number: newSeasonNumber,
                        title: newSeasonTitle,
                        status: "active",
                      },
                    },
                    "new-season"
                  );
                  if (res?.season) {
                    setSeasons((prev) => [res.season!, ...prev]);
                    setNewSeasonTitle("");
                  }
                }}
              >
                Activate Season
              </Button>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle className="text-sm font-semibold">
                Configured Seasons
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-2.5">
              {seasons.map((s) => (
                <div
                  key={String(s.id)}
                  className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 p-3.5"
                >
                  <div>
                    <div className="text-sm font-semibold text-neutral-100">
                      {String(s.title || "")}
                    </div>
                    <div className="text-xs text-neutral-400">
                      {String(s.startsAt || "")} to {String(s.endsAt || "")}
                    </div>
                  </div>
                  <Badge
                    variant={s.status === "active" ? "success" : "secondary"}
                  >
                    {String(s.status || "active")}
                  </Badge>
                </div>
              ))}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="logs">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-sm font-semibold">
                <ScrollText className="h-4 w-4 text-[#FF8C1A]" />
                {V3_COLLECTIONS.moderationLogs} Audit Trail
              </CardTitle>
            </CardHeader>
            <CardContent className="space-y-2">
              {logs.length === 0 ? (
                <p className="text-xs text-neutral-500">
                  No audit logs recorded yet.
                </p>
              ) : (
                logs.map((l) => (
                  <div
                    key={String(l.id)}
                    className="rounded-lg border border-neutral-800 bg-neutral-950/60 p-3 text-xs"
                  >
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <span className="font-semibold text-neutral-100">
                        {String(l.action || "")}
                      </span>
                      <span className="text-neutral-400">
                        {String(l.createdAt || "")}
                      </span>
                    </div>
                    <div className="mt-1 font-mono text-neutral-400">
                      {String(l.targetCollection || "")}/
                      {String(l.targetId || "")} by{" "}
                      {String(l.actorEmail || "")}
                    </div>
                    <div className="mt-1 text-neutral-300">
                      {String(l.details || "")}
                    </div>
                  </div>
                ))
              )}
            </CardContent>
          </Card>
        </TabsContent>
      </Tabs>
    </div>
  );
}
