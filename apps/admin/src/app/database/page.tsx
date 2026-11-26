import { DatabaseWorkspace } from "@/features/database/components/database-workspace";
import {
  getDatabaseInspectorData,
  getOverviewSnapshot,
} from "@/lib/admin/v3-store";

export const dynamic = "force-dynamic";

export default async function DatabasePage() {
  const [inspector, overview] = await Promise.all([
    getDatabaseInspectorData(),
    getOverviewSnapshot(),
  ]);
  return (
    <DatabaseWorkspace
      dryRun={inspector.dryRun}
      initialCollections={inspector.collections}
      telemetry={overview.telemetry}
    />
  );
}
