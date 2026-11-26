import Link from "next/link";
import {
  Activity,
  AlertTriangle,
  Calendar,
  Database,
  Eye,
  MapPin,
  Plus,
  Settings,
  ShieldCheck,
  Users,
} from "lucide-react";
import { getOverviewSnapshot } from "@/lib/admin/v3-store";
import {
  V3_COLLECTIONS,
  V3_STORAGE_PREFIXES,
} from "@/lib/contracts/v3_collections";
import { ExportTelemetryButton } from "@/features/database/components/export-telemetry-button";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";

export const dynamic = "force-dynamic";

export default async function DashboardPage() {
  const snapshot = await getOverviewSnapshot();
  const { counts, config, telemetry, recentLogs, activeSeason } = snapshot;
  const isMaintenanceOn = Boolean(config.maintenanceMode);
  const minVersion = config.minAppVersion || "3.0.0";

  return (
    <div className="space-y-6">
      {/* Top Header */}
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between border-b border-neutral-800/80 pb-6">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-neutral-100">
            Operations Dashboard
          </h1>
          <p className="mt-1 text-xs text-neutral-400">
            Live v3_* Firestore telemetry, explorer activity, and deployment controls for Poke: Iring v3.
          </p>
        </div>

        <div className="flex items-center gap-2.5">
          <ExportTelemetryButton telemetry={telemetry} />
          <Button asChild variant="outline" size="sm" className="gap-1.5">
            <Link href="/database">
              <Database className="h-3.5 w-3.5 text-[#FF8C1A]" />
              Dry-Run &amp; Seed
            </Link>
          </Button>
          <Button
            asChild
            size="sm"
            className="gap-1.5 bg-[#FF8C1A] text-white hover:bg-[#E06D00]"
          >
            <Link href="/events">
              <Plus className="h-3.5 w-3.5" />
              New Event
            </Link>
          </Button>
        </div>
      </div>

      {snapshot.dryRun && (
        <div className="rounded-xl border border-amber-500/30 bg-amber-500/10 p-4 text-xs text-amber-200">
          Preview Mode: Firebase Admin credentials are not configured in this environment. Values shown reflect baseline v3 catalogs.
        </div>
      )}

      {telemetry.totalMockRecords > 0 && (
        <div className="flex flex-col gap-3 rounded-xl border border-amber-500/30 bg-amber-500/10 p-4 text-xs text-amber-200 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex items-start gap-2.5">
            <AlertTriangle className="h-4 w-4 shrink-0 text-amber-400 mt-0.5" />
            <div>
              <span className="font-semibold text-amber-100">
                {telemetry.totalMockRecords} development seed/mock record
                {telemetry.totalMockRecords === 1 ? "" : "s"} detected in v3_*
                Firestore.
              </span>{" "}
              Purge seed data in the Database &amp; Dry-Run Center before launching a live test run.
            </div>
          </div>
          <Button asChild size="sm" variant="outline" className="shrink-0">
            <Link href="/database">Open Dry-Run Center &rarr;</Link>
          </Button>
        </div>
      )}

      {/* Tabs */}
      <Tabs defaultValue="overview" className="space-y-6">
        <TabsList>
          <TabsTrigger value="overview">Overview</TabsTrigger>
          <TabsTrigger value="activities">Live Explorer Feed</TabsTrigger>
          <TabsTrigger value="system">System State</TabsTrigger>
        </TabsList>

        <TabsContent value="overview" className="space-y-6">
          {/* KPI Cards Grid */}
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
                <CardTitle className="text-xs font-medium text-neutral-400">
                  Verified Cat Sightings
                </CardTitle>
                <Eye className="h-4 w-4 text-[#FF8C1A]" />
              </CardHeader>
              <CardContent>
                <div className="text-2xl font-bold text-neutral-100">
                  {counts.sightings.toLocaleString()}
                </div>
                <p className="text-[11px] text-neutral-400 mt-1">
                  {telemetry.sightingsLast7Days} logged in the last 7 days
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
                <CardTitle className="text-xs font-medium text-neutral-400">
                  Registered Explorers
                </CardTitle>
                <Users className="h-4 w-4 text-neutral-500" />
              </CardHeader>
              <CardContent>
                <div className="text-2xl font-bold text-neutral-100">
                  {counts.users.toLocaleString()}
                </div>
                <p className="text-[11px] text-neutral-400 mt-1">
                  {counts.territories} cities &bull; {counts.barangays} barangays
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
                <CardTitle className="text-xs font-medium text-neutral-400">
                  Active Events
                </CardTitle>
                <Calendar className="h-4 w-4 text-[#FF8C1A]" />
              </CardHeader>
              <CardContent>
                <div className="text-2xl font-bold text-neutral-100">
                  {counts.activeEvents} Active
                </div>
                <p className="text-[11px] text-neutral-400 mt-1">
                  {counts.events} total configured event
                  {counts.events === 1 ? "" : "s"}
                </p>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
                <CardTitle className="text-xs font-medium text-neutral-400">
                  Game Server State
                </CardTitle>
                <Activity
                  className={`h-4 w-4 ${
                    isMaintenanceOn ? "text-red-400" : "text-emerald-400"
                  }`}
                />
              </CardHeader>
              <CardContent>
                <div className="text-2xl font-bold text-neutral-100">
                  {isMaintenanceOn ? "Maintenance" : "Online"}
                </div>
                <div className="mt-1 flex items-center gap-1.5">
                  <Badge
                    variant={isMaintenanceOn ? "destructive" : "success"}
                    className="text-[10px] px-1.5 py-0"
                  >
                    {isMaintenanceOn ? "Access Locked" : "Full Access"}
                  </Badge>
                  <span className="text-[11px] text-neutral-500 font-mono">
                    min v{minVersion}
                  </span>
                </div>
              </CardContent>
            </Card>
          </div>

          {/* Activity Chart & Live Feed Grid */}
          <div className="grid grid-cols-1 gap-6 lg:grid-cols-7">
            <Card className="lg:col-span-4">
              <CardHeader>
                <CardTitle className="text-sm font-semibold">
                  7-Day Cat Sightings Volume
                </CardTitle>
                <CardDescription>
                  Daily count of verified non-mock sightings in {V3_COLLECTIONS.sightings}.
                </CardDescription>
              </CardHeader>
              <CardContent>
                <div className="h-64 flex items-end justify-between gap-3 pt-6 px-2">
                  {telemetry.weeklyActivity.map((bar) => (
                    <div
                      key={bar.dateKey}
                      className="flex-1 flex flex-col items-center gap-2 h-full justify-end group"
                    >
                      <span className="text-[10px] font-mono text-neutral-400">
                        {bar.sightings}
                      </span>
                      <div className="relative w-full flex items-end justify-center h-44">
                        <div
                          style={{ height: bar.height }}
                          className={`w-full max-w-[28px] rounded-t-md transition-all duration-300 ${
                            bar.sightings > 0
                              ? "bg-[#FF8C1A] group-hover:bg-[#FFA242]"
                              : "bg-neutral-800"
                          }`}
                        />
                      </div>
                      <span className="text-[11px] font-medium text-neutral-400">
                        {bar.day}
                      </span>
                    </div>
                  ))}
                </div>
                <div className="mt-4 flex items-center justify-center gap-6 border-t border-neutral-800/80 pt-4 text-xs text-neutral-400">
                  <span className="flex items-center gap-2">
                    <span className="h-2 w-2 rounded-full bg-[#FF8C1A]" />
                    Live Community Sightings
                  </span>
                  <span className="flex items-center gap-2">
                    <MapPin className="h-3.5 w-3.5 text-neutral-500" />
                    {counts.territories} Active City Boundaries
                  </span>
                </div>
              </CardContent>
            </Card>

            <Card className="lg:col-span-3">
              <CardHeader>
                <CardTitle className="text-sm font-semibold">
                  Live Explorer Stream
                </CardTitle>
                <CardDescription>
                  Real-time registrations, sightings, and 24h stories from v3_* Firestore.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-4">
                {telemetry.recentActivity.length === 0 ? (
                  <div className="rounded-lg border border-dashed border-neutral-800 bg-neutral-950/60 p-6 text-center">
                    <p className="text-xs font-medium text-neutral-300">
                      Clean Slate &mdash; Zero Player Activity Yet
                    </p>
                    <p className="mt-1 text-[11px] text-neutral-500 leading-relaxed">
                      No explorer sightings or stories have been recorded in v3_* collections yet.
                    </p>
                  </div>
                ) : (
                  telemetry.recentActivity.slice(0, 6).map((item) => (
                    <div
                      key={item.id}
                      className="flex items-start justify-between gap-3 border-b border-neutral-800/50 pb-3 last:border-0 last:pb-0"
                    >
                      <div className="space-y-0.5">
                        <div className="flex items-center gap-2">
                          <span className="text-xs font-semibold text-neutral-100">
                            {item.actor}
                          </span>
                          <Badge
                            variant="outline"
                            className="text-[10px] py-0 px-1.5 font-normal"
                          >
                            {item.badge}
                          </Badge>
                        </div>
                        <p className="text-[11px] text-neutral-400 leading-snug">
                          {item.action}
                        </p>
                      </div>
                      <span className="text-[10px] text-neutral-500 shrink-0">
                        {item.relativeTime}
                      </span>
                    </div>
                  ))
                )}
              </CardContent>
            </Card>
          </div>

          {/* Remote Controls Status & Recent Audit */}
          <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
            <Card>
              <CardHeader className="flex flex-row items-center justify-between pb-3">
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Remote Controls State
                  </CardTitle>
                  <CardDescription>
                    Live feature flags in {V3_COLLECTIONS.appConfig}/global
                  </CardDescription>
                </div>
                <ShieldCheck className="h-4 w-4 text-[#FF8C1A]" />
              </CardHeader>
              <CardContent className="space-y-2.5 text-xs">
                <div className="flex items-center justify-between border-b border-neutral-800/60 pb-2">
                  <span className="text-neutral-400">Explorer Showcase</span>
                  <Badge
                    variant={config.showcaseEnabled ? "success" : "destructive"}
                  >
                    {config.showcaseEnabled ? "Visible" : "Hidden"}
                  </Badge>
                </div>
                <div className="flex items-center justify-between border-b border-neutral-800/60 pb-2">
                  <span className="text-neutral-400">Notifications</span>
                  <Badge
                    variant={
                      config.notificationsEnabled ? "success" : "destructive"
                    }
                  >
                    {config.notificationsEnabled ? "Enabled" : "Paused"}
                  </Badge>
                </div>
                <div className="flex items-center justify-between border-b border-neutral-800/60 pb-2">
                  <span className="text-neutral-400">Photo Capture</span>
                  <Badge
                    variant={config.capturePaused ? "destructive" : "success"}
                  >
                    {config.capturePaused ? "Paused" : "Active"}
                  </Badge>
                </div>
                <div className="flex items-center justify-between border-b border-neutral-800/60 pb-2">
                  <span className="text-neutral-400">Global 2x Paw Points</span>
                  <Badge
                    variant={
                      config.doublePointsGlobal ? "default" : "secondary"
                    }
                  >
                    {config.doublePointsGlobal ? "2x Active" : "1x Standard"}
                  </Badge>
                </div>
                <div className="flex items-center justify-between">
                  <span className="text-neutral-400">Active Season</span>
                  <span className="font-semibold text-neutral-200">
                    {activeSeason?.title || "None"}
                  </span>
                </div>
              </CardContent>
            </Card>

            <Card>
              <CardHeader className="flex flex-row items-center justify-between pb-3">
                <div>
                  <CardTitle className="text-sm font-semibold">
                    Recent Moderation Audit
                  </CardTitle>
                  <CardDescription>
                    Latest entries from {V3_COLLECTIONS.moderationLogs}
                  </CardDescription>
                </div>
                <Badge variant="outline" className="font-mono text-[10px]">
                  {counts.openFlags} open flags
                </Badge>
              </CardHeader>
              <CardContent className="space-y-2">
                {recentLogs.length === 0 ? (
                  <p className="text-xs text-neutral-500">
                    No audit entries recorded yet.
                  </p>
                ) : (
                  recentLogs.slice(0, 5).map((log) => (
                    <div
                      key={String(log.id)}
                      className="flex items-center justify-between rounded-lg border border-neutral-800 bg-neutral-950/60 px-3 py-2 text-xs"
                    >
                      <div>
                        <span className="font-semibold text-neutral-200">
                          {String(log.action || "action")}
                        </span>
                        <span className="ml-2 font-mono text-[11px] text-neutral-500">
                          {String(log.targetCollection || "")}/
                          {String(log.targetId || "")}
                        </span>
                      </div>
                      <span className="text-[11px] text-neutral-400">
                        {String(log.actorEmail || "")}
                      </span>
                    </div>
                  ))
                )}
              </CardContent>
            </Card>
          </div>

          {/* Quick Management Shortcuts */}
          <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
            <Card className="hover:border-neutral-700 transition-colors">
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-sm font-semibold">
                  Event Studio &amp; Preview
                </CardTitle>
                <Calendar className="h-4 w-4 text-[#FF8C1A]" />
              </CardHeader>
              <CardContent>
                <p className="text-xs text-neutral-400 leading-relaxed mb-4">
                  Author festival banners, launch popups, and non-transactional Care Drive info modals with 1:1 mobile preview.
                </p>
                <Button asChild variant="outline" size="sm" className="w-full">
                  <Link href="/events">Open Event Studio &rarr;</Link>
                </Button>
              </CardContent>
            </Card>

            <Card className="hover:border-neutral-700 transition-colors">
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-sm font-semibold">
                  Database &amp; Dry-Run Center
                </CardTitle>
                <Database className="h-4 w-4 text-[#FF8C1A]" />
              </CardHeader>
              <CardContent>
                <p className="text-xs text-neutral-400 leading-relaxed mb-4">
                  Inspect v3_* counts, purge seed docs, and populate canonical Dex, Quest, and Territory catalogs.
                </p>
                <Button asChild variant="outline" size="sm" className="w-full">
                  <Link href="/database">Open Dry-Run Center &rarr;</Link>
                </Button>
              </CardContent>
            </Card>

            <Card className="hover:border-neutral-700 transition-colors">
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-sm font-semibold">
                  Remote App Configuration
                </CardTitle>
                <Settings className="h-4 w-4 text-neutral-400" />
              </CardHeader>
              <CardContent>
                <p className="text-xs text-neutral-400 leading-relaxed mb-4">
                  Control showcase visibility, notifications, capture pause notices, maintenance locks, and minimum semver.
                </p>
                <Button asChild variant="outline" size="sm" className="w-full">
                  <Link href="/config">Open Remote Config &rarr;</Link>
                </Button>
              </CardContent>
            </Card>
          </div>
        </TabsContent>

        <TabsContent value="activities" className="space-y-4">
          <Card>
            <CardHeader>
              <CardTitle className="text-sm font-semibold">
                Full Live Activity Stream
              </CardTitle>
              <CardDescription>
                Chronological stream of verified non-mock explorer actions in v3_* Firestore.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3">
              {telemetry.recentActivity.length === 0 ? (
                <div className="py-10 text-center text-xs text-neutral-500">
                  No verified explorer activity recorded yet.
                </div>
              ) : (
                telemetry.recentActivity.map((item) => (
                  <div
                    key={item.id}
                    className="flex items-center justify-between text-xs p-3 rounded-lg border border-neutral-800 bg-neutral-900/60"
                  >
                    <div>
                      <span className="font-semibold text-neutral-200">
                        {item.actor}
                      </span>{" "}
                      <span className="text-neutral-500">({item.badge})</span>:{" "}
                      <span className="text-neutral-400">{item.action}</span>
                    </div>
                    <span className="text-[11px] text-neutral-500">
                      {item.relativeTime}
                    </span>
                  </div>
                ))
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="system" className="space-y-4">
          <Card>
            <CardHeader>
              <CardTitle className="text-sm font-semibold">
                System Diagnostics
              </CardTitle>
              <CardDescription>
                Firebase Admin SDK, Cloud Firestore v3_* isolation, and v3/ Storage prefixes.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3 font-mono text-xs text-neutral-400">
              <div>
                Firestore Admin SDK:{" "}
                {snapshot.adminConfigured
                  ? "Connected"
                  : "Missing Env Credentials"}
              </div>
              <div>Target Mobile Semver: v{minVersion}</div>
              <div>Seeded Cities: {counts.territories}</div>
              <div>Seeded Barangays: {counts.barangays}</div>
              <div>Detected Seed/Mock Docs: {telemetry.totalMockRecords}</div>
              <div className="pt-2 flex flex-wrap gap-1.5">
                {Object.values(V3_STORAGE_PREFIXES).map((prefix) => (
                  <Badge key={prefix} variant="outline" className="font-mono">
                    {`${prefix}/*`}
                  </Badge>
                ))}
              </div>
            </CardContent>
          </Card>
        </TabsContent>
      </Tabs>
    </div>
  );
}
