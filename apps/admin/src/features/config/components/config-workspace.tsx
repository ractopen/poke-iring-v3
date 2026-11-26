"use client";

import React, { useState } from "react";
import {
  AlertCircle,
  Bell,
  CameraOff,
  Check,
  LayoutGrid,
  Megaphone,
  Save,
  ShieldAlert,
  Sparkles,
  Wrench,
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
import { Switch } from "@/components/ui/switch";
import { V3_COLLECTIONS } from "@/lib/contracts/v3_collections";
import type { GlobalAppConfig } from "@/lib/security/validators";

interface Props {
  dryRun: boolean;
  initialConfig: GlobalAppConfig;
}

export function ConfigWorkspace({ dryRun, initialConfig }: Props) {
  const [config, setConfig] = useState<GlobalAppConfig>({
    ...initialConfig,
    showcaseEnabled: initialConfig.showcaseEnabled ?? true,
    notificationsEnabled: initialConfig.notificationsEnabled ?? true,
    capturePaused: initialConfig.capturePaused ?? false,
    capturePausedMessage:
      initialConfig.capturePausedMessage ||
      "Photo capture is temporarily paused by moderators. Exploring and map viewing remain open.",
  });
  const [saving, setSaving] = useState(false);
  const [feedback, setFeedback] = useState<{
    type: "success" | "error";
    message: string;
  } | null>(null);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setSaving(true);
    setFeedback(null);

    try {
      const res = await fetch("/api/admin/actions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          type: "update_config",
          payload: {
            maintenanceMode: config.maintenanceMode,
            maintenanceMessage: config.maintenanceMessage,
            minAppVersion: config.minAppVersion,
            doublePointsGlobal: config.doublePointsGlobal,
            isBroadcastActive: config.isBroadcastActive,
            broadcastBanner: config.broadcastBanner,
            showcaseEnabled: config.showcaseEnabled,
            notificationsEnabled: config.notificationsEnabled,
            capturePaused: config.capturePaused,
            capturePausedMessage: config.capturePausedMessage,
          },
        }),
      });
      const json = (await res.json()) as {
        ok?: boolean;
        dryRun?: boolean;
        error?: string;
      };
      if (!res.ok || !json.ok) {
        setFeedback({
          type: "error",
          message: json.error || "Failed to update configuration.",
        });
        return;
      }
      setFeedback({
        type: "success",
        message: json.dryRun
          ? "Configuration validated in preview mode."
          : `Configuration saved to ${V3_COLLECTIONS.appConfig}/global.`,
      });
    } catch {
      setFeedback({
        type: "error",
        message: "Network error updating configuration.",
      });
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
            Firebase Admin credentials are not configured in this environment. Updates validate in preview mode.
          </p>
        </div>
      )}

      {feedback && (
        <div
          className={`rounded-xl border p-4 text-xs flex items-center gap-2 ${
            feedback.type === "success"
              ? "border-emerald-500/30 bg-emerald-500/10 text-emerald-400"
              : "border-red-500/30 bg-red-500/10 text-red-400"
          }`}
          role="status"
        >
          {feedback.type === "success" ? (
            <Check className="h-4 w-4 shrink-0" />
          ) : (
            <ShieldAlert className="h-4 w-4 shrink-0" />
          )}
          {feedback.message}
        </div>
      )}

      {/* Header */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between border-b border-neutral-800/80 pb-6">
        <div>
          <div className="flex items-center gap-2.5">
            <h1 className="text-2xl font-bold tracking-tight text-neutral-100">
              Remote App Configuration
            </h1>
            <Badge variant="outline" className="font-mono text-[11px]">
              {V3_COLLECTIONS.appConfig}/global
            </Badge>
          </div>
          <p className="text-xs text-neutral-400 mt-1">
            Control showcase visibility, notifications, capture pause notices, maintenance locks, and minimum semver.
          </p>
        </div>

        <Button
          type="button"
          onClick={handleSubmit}
          disabled={saving}
          className="gap-2 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
        >
          <Save className="h-4 w-4" />
          {saving ? "Saving..." : "Save Configuration"}
        </Button>
      </div>

      <form onSubmit={handleSubmit} className="space-y-6">
        {/* Showcase Toggle */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-neutral-800 bg-neutral-800/50 text-[#FF8C1A]">
                  <LayoutGrid className="h-4 w-4" />
                </div>
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Explorer Showcase Enabled
                  </CardTitle>
                  <CardDescription>
                    Controls visibility of the 9-card Explorer Showcase and profile showcase sheet on mobile clients.
                  </CardDescription>
                </div>
              </div>
              <Switch
                id="toggle-showcase"
                checked={config.showcaseEnabled}
                onCheckedChange={(checked) =>
                  setConfig((prev) => ({ ...prev, showcaseEnabled: checked }))
                }
              />
            </div>
          </CardHeader>
        </Card>

        {/* Notifications Toggle */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-neutral-800 bg-neutral-800/50 text-[#FF8C1A]">
                  <Bell className="h-4 w-4" />
                </div>
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Notifications Enabled
                  </CardTitle>
                  <CardDescription>
                    Enables or pauses inactivity reminders and Alerts modal delivery across mobile clients.
                  </CardDescription>
                </div>
              </div>
              <Switch
                id="toggle-notifications"
                checked={config.notificationsEnabled}
                onCheckedChange={(checked) =>
                  setConfig((prev) => ({
                    ...prev,
                    notificationsEnabled: checked,
                  }))
                }
              />
            </div>
          </CardHeader>
        </Card>

        {/* Feature-Pause Announcement Control */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-neutral-800 bg-neutral-800/50 text-amber-400">
                  <CameraOff className="h-4 w-4" />
                </div>
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Pause Photo Capture (Feature-Pause Announcement)
                  </CardTitle>
                  <CardDescription>
                    Pauses live AI Cat Scanner capture on mobile while displaying the announcement message below.
                  </CardDescription>
                </div>
              </div>
              <Switch
                id="toggle-capture-paused"
                checked={config.capturePaused}
                onCheckedChange={(checked) =>
                  setConfig((prev) => ({ ...prev, capturePaused: checked }))
                }
              />
            </div>
          </CardHeader>
          <CardContent className="pt-0">
            <div className="space-y-1.5">
              <Label htmlFor="capture-paused-msg">
                Capture Paused Announcement Message
              </Label>
              <Input
                id="capture-paused-msg"
                type="text"
                value={config.capturePausedMessage}
                onChange={(e) =>
                  setConfig((prev) => ({
                    ...prev,
                    capturePausedMessage: e.target.value,
                  }))
                }
                placeholder="Photo capture is temporarily paused by moderators. Exploring and map viewing remain open."
                className="text-xs"
              />
            </div>
          </CardContent>
        </Card>

        {/* Maintenance Mode & Kill Switch */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-neutral-800 bg-neutral-800/50 text-neutral-300">
                  <Wrench className="h-4 w-4" />
                </div>
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Maintenance Kill-Switch
                  </CardTitle>
                  <CardDescription>
                    Locks mobile client sessions behind the maintenance lockout screen.
                  </CardDescription>
                </div>
              </div>
              <Switch
                id="toggle-maintenance"
                checked={config.maintenanceMode}
                onCheckedChange={(checked) =>
                  setConfig((prev) => ({ ...prev, maintenanceMode: checked }))
                }
              />
            </div>
          </CardHeader>
          <CardContent className="pt-0">
            <div className="space-y-1.5">
              <Label htmlFor="maintenance-msg">Maintenance Screen Message</Label>
              <textarea
                id="maintenance-msg"
                rows={2}
                value={config.maintenanceMessage}
                onChange={(e) =>
                  setConfig((prev) => ({
                    ...prev,
                    maintenanceMessage: e.target.value,
                  }))
                }
                className="flex w-full rounded-md border border-neutral-800 bg-neutral-950 px-3 py-2 text-xs text-neutral-100 placeholder:text-neutral-500 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-neutral-400"
              />
            </div>
          </CardContent>
        </Card>

        {/* Version Enforcement */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-3">
              <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-neutral-800 bg-neutral-800/50 text-neutral-300">
                <ShieldAlert className="h-4 w-4" />
              </div>
              <div>
                <CardTitle className="text-sm font-semibold">
                  Client Version Enforcement
                </CardTitle>
                <CardDescription>
                  Minimum semver required by mobile clients before entering online play.
                </CardDescription>
              </div>
            </div>
          </CardHeader>
          <CardContent className="pt-0">
            <div className="max-w-xs space-y-1.5">
              <Label htmlFor="min-app-version">
                Minimum Required App Version
              </Label>
              <Input
                id="min-app-version"
                type="text"
                required
                value={config.minAppVersion}
                onChange={(e) =>
                  setConfig((prev) => ({
                    ...prev,
                    minAppVersion: e.target.value,
                  }))
                }
                placeholder="3.0.0"
                className="font-mono text-xs"
              />
            </div>
          </CardContent>
        </Card>

        {/* Broadcast Announcement Banner */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-neutral-800 bg-neutral-800/50 text-neutral-300">
                  <Megaphone className="h-4 w-4" />
                </div>
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Live Broadcast Banner
                  </CardTitle>
                  <CardDescription>
                    Display an announcement strip at the top of Explorer Home.
                  </CardDescription>
                </div>
              </div>
              <Switch
                id="toggle-broadcast"
                checked={config.isBroadcastActive}
                onCheckedChange={(checked) =>
                  setConfig((prev) => ({
                    ...prev,
                    isBroadcastActive: checked,
                  }))
                }
              />
            </div>
          </CardHeader>
          <CardContent className="pt-0">
            <div className="space-y-1.5">
              <Label htmlFor="broadcast-banner">Banner Message Text</Label>
              <Input
                id="broadcast-banner"
                type="text"
                value={config.broadcastBanner}
                onChange={(e) =>
                  setConfig((prev) => ({
                    ...prev,
                    broadcastBanner: e.target.value,
                  }))
                }
                placeholder="Live announcement banner text"
                className="text-xs"
              />
            </div>
          </CardContent>
        </Card>

        {/* Global Double Paw Points */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex h-9 w-9 items-center justify-center rounded-lg border border-neutral-800 bg-neutral-800/50 text-[#FF8C1A]">
                  <Sparkles className="h-4 w-4" />
                </div>
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Global 2x Paw Points
                  </CardTitle>
                  <CardDescription>
                    Doubles Paw Points awarded on verified cat captures and boops.
                  </CardDescription>
                </div>
              </div>
              <Switch
                id="toggle-double-points"
                checked={config.doublePointsGlobal}
                onCheckedChange={(checked) =>
                  setConfig((prev) => ({
                    ...prev,
                    doublePointsGlobal: checked,
                  }))
                }
              />
            </div>
          </CardHeader>
        </Card>
      </form>
    </div>
  );
}
