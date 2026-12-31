using System.Text;
using Tui;
using Xunit;

/// <summary>The scroll bar (#279): where it is drawn, that the text keeps left of it, and what the mouse does on it.</summary>
public sealed class ScrollBarTests : IDisposable
{
    readonly string _dir = Path.Combine(Path.GetTempPath(), "blueedit-tests-" + Guid.NewGuid().ToString("N"));

    public ScrollBarTests() => Directory.CreateDirectory(_dir);
    public void Dispose() { try { Directory.Delete(_dir, true); } catch (IOException) { } }

    EditorView Open(string name, string text, int w = 40, int h = 10, bool bar = true)
    {
        var p = Path.Combine(_dir, name);
        File.WriteAllText(p, text, new UTF8Encoding(false));
        var e = new EditorView();
        e.Load(p);
        e.SetArea(new Rect(0, 0, w, h));
        e.ScrollBarOn = bar;
        return e;
    }

    static string Lines(int n) => string.Join("\n", Enumerable.Range(1, n).Select(i => "line" + i));

    static Screen Drawn(EditorView e)
    {
        var s = new Screen(e.Area.W, e.Area.H);
        e.Draw(s);
        return s;
    }

    static string Bar(Screen s) => new(Enumerable.Range(0, s.Height).Select(y => s.CharAt(s.Width - 1, y)).ToArray());

    static void Click(EditorView e, int x, int y)
    {
        e.HandleMouse(new MouseInput(MouseKind.Down, 0, x, y));
        e.HandleMouse(new MouseInput(MouseKind.Up, 0, x, y));
    }

    [Fact]
    public void Off_by_default_in_the_view_and_the_settings_and_read_from_them()
    {
        Assert.False(new EditorView().ScrollBarOn);
        Assert.False(new Settings().ScrollBar);
        var p = Path.Combine(_dir, "settings.json");
        File.WriteAllText(p, """{ "scrollBar": true }""");
        var (s, error) = Settings.Load(p);
        Assert.True(s.ScrollBar);
        Assert.Null(error);
    }

    [Theory]
    [InlineData(0, 100, 10, 0, 1)]
    [InlineData(90, 100, 10, 9, 1)]
    [InlineData(45, 100, 10, 4, 1)]
    [InlineData(0, 20, 10, 0, 5)]
    [InlineData(10, 20, 10, 5, 5)]
    [InlineData(0, 5, 10, 0, 10)]
    public void The_thumb_is_the_share_on_screen_placed_by_the_top_row(int top, int total, int h, int start, int size) =>
        Assert.Equal((start, size), EditorView.Thumb(top, total, h));

    [Fact]
    public void Drawn_in_the_last_column_and_the_text_keeps_left_of_it()
    {
        var e = Open("a.cs", new string('x', 60) + "\n" + Lines(19));     // code: not wrapped, 20 rows
        var s = Drawn(e);
        Assert.Equal("█████░░░░░", Bar(s));
        Assert.Equal('x', s.CharAt(38, 0));       // the long line runs up to the bar, not under it
        e.ScrollBarOn = false;
        Assert.DoesNotContain('█', Bar(Drawn(e)));
    }

    [Fact]
    public void A_short_file_has_the_bar_too_its_thumb_the_whole_height()
    {
        var e = Open("a.txt", "one\ntwo\n");
        Assert.Equal(new string('█', 10), Bar(Drawn(e)));
    }

    [Fact]
    public void A_wrapped_line_wraps_left_of_the_bar()
    {
        var e = Open("a.md", string.Join(" ", Enumerable.Repeat("word", 30)), w: 30);
        var s = Drawn(e);
        for (int y = 0; y < 10; y++) Assert.NotEqual('w', s.CharAt(28 + 1, y));
        Assert.All(Enumerable.Range(0, 10), y => Assert.True(s.CharAt(29, y) is '█' or '░'));
    }

    [Fact]
    public void A_click_below_the_thumb_turns_a_page_and_above_it_back_the_caret_staying()
    {
        var e = Open("a.txt", Lines(100));
        Click(e, 39, 9);
        Assert.Equal(9, e.TopRow);
        Assert.Equal((0, 0), (e.Row, e.Col));
        Click(e, 39, 0);
        Assert.Equal(0, e.TopRow);
    }

    [Fact]
    public void The_thumb_dragged_to_the_bottom_shows_the_end()
    {
        var e = Open("a.txt", Lines(100));
        e.HandleMouse(new MouseInput(MouseKind.Down, 0, 39, 0));
        e.HandleMouse(new MouseInput(MouseKind.Drag, 0, 39, 9));
        e.HandleMouse(new MouseInput(MouseKind.Up, 0, 39, 9));
        Assert.Equal(90, e.TopRow);
        Assert.Equal((0, 0), (e.Row, e.Col));
    }

    [Fact]
    public void A_narrow_window_has_no_bar()
    {
        var e = Open("a.txt", Lines(30), w: 20);
        Assert.StartsWith("line1", new string(Enumerable.Range(0, 20).Select(x => Drawn(e).CharAt(x, 0)).ToArray()), StringComparison.Ordinal);
        Assert.DoesNotContain('█', Bar(Drawn(e)));
    }
}
