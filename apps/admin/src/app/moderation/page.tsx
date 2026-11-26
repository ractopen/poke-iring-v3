import { ModerationWorkspace } from "@/features/moderation/components/moderation-workspace";
import { getModerationWorkspaceData } from "@/lib/admin/v3-store";

export const dynamic = "force-dynamic";

export default async function ModerationPage() {
  const data = await getModerationWorkspaceData();
  return (
    <ModerationWorkspace
      dryRun={data.dryRun}
      initialData={{
        flags: data.flags,
        sightings: data.sightings,
        stories: data.stories,
        users: data.users,
        quests: data.quests,
        seasons: data.seasons,
        logs: data.logs,
      }}
    />
  );
}
