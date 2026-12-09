package playtests;

/** Playtest 1: 5x5 Grid, Path selection with diagonal adjacency, live word preview. **/
class GridPathState extends GridScene
{
	public function new()
	{
		super();
		title = "Playtest 1: Grid and Path";
		help = "Click adjacent tiles (or drag) to build a Path. Click the last tile or drag back to undo. Enter submits.";
	}
}
