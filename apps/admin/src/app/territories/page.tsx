import { TerritoriesWorkspace } from "@/features/territories/components/territories-workspace";
import { getTerritoriesWorkspaceData } from "@/lib/admin/v3-store";

export const dynamic = "force-dynamic";

export default async function TerritoriesPage() {
  const data = await getTerritoriesWorkspaceData();
  return (
    <TerritoriesWorkspace
      dryRun={data.dryRun}
      initialTerritories={data.territories}
    />
  );
}
