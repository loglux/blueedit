using Xunit;

/// <summary>The states worked out again after an edit from the old ones (only the changed lines) are the states a
/// whole pass gives: for random edits of every kind, in languages with multi-line blocks.</summary>
public sealed class HighlighterStatesTests
{
    static readonly string[] Pieces =
    [
        "plain words here", "```", "```csharp", "$$", "x^2 + y^2", "/*", "*/", "<!--", "-->", "| a | b |", "# Heading",
        "- item", "", "    code", "\\begin{equation}", "\\end{equation}", "% comment", "\"str", "int x = 1; // c",
    ];

    [Theory]
    [InlineData("a.md")]
    [InlineData("a.cs")]
    [InlineData("a.tex")]
    public void After_any_edit_the_states_are_those_of_a_whole_pass(string file)
    {
        var lang = Languages.ForPath(file);
        Assert.NotNull(lang);
        var rnd = new Random(7);
        var lines = Enumerable.Range(0, 60).Select(_ => Pieces[rnd.Next(Pieces.Length)]).ToList();
        var old = Highlighter.States(lines, lang);
        var oldLines = lines.ToArray();
        for (int step = 0; step < 3000; step++)
        {
            int i = rnd.Next(lines.Count);
            switch (rnd.Next(6))
            {
                case 0: lines[i] = lines[i] + (char)('a' + rnd.Next(26)); break;                      // a letter typed
                case 1: lines[i] = Pieces[rnd.Next(Pieces.Length)]; break;                            // a line replaced
                case 2: lines.Insert(i, Pieces[rnd.Next(Pieces.Length)]); break;                      // Enter, a paste
                case 3: if (lines.Count > 1) lines.RemoveAt(i); break;                                // a line deleted
                case 4: lines.InsertRange(i, Enumerable.Range(0, rnd.Next(1, 5)).Select(_ => Pieces[rnd.Next(Pieces.Length)])); break;
                default: if (lines.Count > 5) lines.RemoveRange(i, Math.Min(rnd.Next(1, 4), lines.Count - i - 1)); break;
            }
            var incremental = Highlighter.States(lines, lang, old, oldLines);
            Assert.Equal(Highlighter.States(lines, lang), incremental);
            old = incremental; oldLines = lines.ToArray();
        }
    }

    [Fact]
    public void Nothing_changed_gives_the_same_states_back()
    {
        var lang = Languages.ForPath("a.md");
        var lines = new List<string> { "a", "```", "b" };
        var old = Highlighter.States(lines, lang);
        Assert.Same(old, Highlighter.States(lines, lang, old, lines.ToArray()));
    }

    [Fact]
    public void An_opened_block_changes_every_state_after_it()
    {
        var lang = Languages.ForPath("a.md");
        var lines = Enumerable.Repeat("text", 10).ToList();
        var old = Highlighter.States(lines, lang);
        var oldLines = lines.ToArray();
        lines[2] = "```";
        var s = Highlighter.States(lines, lang, old, oldLines);
        Assert.All(Enumerable.Range(3, 8), k => Assert.NotEqual(0, s[k]));
        Assert.Equal(Highlighter.States(lines, lang), s);
    }
}
