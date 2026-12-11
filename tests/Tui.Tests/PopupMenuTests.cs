using Tui;
using Xunit;

/// <summary>The right-click menu's window (<see cref="PopupMenu"/>): where it opens, and how keys and the mouse pick.</summary>
public class PopupMenuTests
{
    static List<MenuItem> Items(List<string> ran) =>
    [
        new("word", "", () => ran.Add("word")),
        MenuItem.Separator,
        new("Cu_t", "Ctrl+X", () => ran.Add("cut")),
        new("_Copy", "Ctrl+C", () => ran.Add("copy")),
    ];

    [Fact]
    public void It_opens_at_the_click_and_draws_its_items_with_a_rule_between_the_groups()
    {
        var term = new FakeTerminal().Keys(new KeyInput(Key.Escape));
        var menu = new TuiApp(term).RunModal(new PopupMenu(Items([]), 10, 5));
        Assert.Null(menu.Chosen);
        Assert.Equal('┏', term.Screen.CharAt(10, 5));
        Assert.Contains("word", term.Row(6), StringComparison.Ordinal);
        Assert.StartsWith("┠──", term.Row(7)[10..], StringComparison.Ordinal);
        Assert.Contains("Cut", term.Row(8), StringComparison.Ordinal);
        Assert.Contains("Ctrl+X", term.Row(8), StringComparison.Ordinal);
    }

    [Fact]
    public void Near_the_bottom_right_corner_it_opens_up_and_to_the_left_inside_the_screen()
    {
        var term = new FakeTerminal(40, 12).Keys(new KeyInput(Key.Escape));
        new TuiApp(term).RunModal(new PopupMenu(Items([]), 38, 10));
        // six rows (four items and the frame) end on the row above the click; the shadow fits on the right
        Assert.Equal('┗', term.Screen.CharAt(term.Screen.Width - 2 - MenuWidth(), 9));
        Assert.Equal('┏', term.Screen.CharAt(term.Screen.Width - 2 - MenuWidth(), 4));
    }

    static int MenuWidth() => 1 + "Copy".Length + 2 + "Ctrl+X".Length + 1 + 2;

    [Fact]
    public void Arrows_skip_the_rule_and_enter_picks_the_item()
    {
        var term = new FakeTerminal().Keys(new KeyInput(Key.Down), new KeyInput(Key.Enter));
        var menu = new TuiApp(term).RunModal(new PopupMenu(Items([]), 0, 0));
        Assert.Equal("Cu_t", menu.Chosen?.Label);
    }

    [Fact]
    public void An_items_letter_picks_it_in_either_layout()
    {
        var term = new FakeTerminal().Keys(new KeyInput(Key.Character, 'с'));      // Russian "с" is the C key
        Assert.Equal("_Copy", new TuiApp(term).RunModal(new PopupMenu(Items([]), 0, 0)).Chosen?.Label);
    }

    [Fact]
    public void The_menu_does_not_run_the_item_its_opener_does()
    {
        var ran = new List<string>();
        var term = new FakeTerminal().Keys(new KeyInput(Key.Enter));
        var menu = new TuiApp(term).RunModal(new PopupMenu(Items(ran), 0, 0));
        Assert.Empty(ran);
        menu.Chosen!.Run();
        Assert.Equal(["word"], ran);
    }

    [Fact]
    public void The_release_of_the_opening_button_is_ignored_a_press_on_an_item_picks_it_and_outside_closes()
    {
        // the frame at row 3, "word" on row 4, the rule on 5, Cut on 6
        var term = new FakeTerminal().Keys(new MouseInput(MouseKind.Up, 2, 4, 3), new MouseInput(MouseKind.Down, 0, 6, 6));
        Assert.Equal("Cu_t", new TuiApp(term).RunModal(new PopupMenu(Items([]), 4, 3)).Chosen?.Label);

        term = new FakeTerminal().Keys(new MouseInput(MouseKind.Down, 0, 6, 5), new MouseInput(MouseKind.Down, 0, 60, 20));
        Assert.Null(new TuiApp(term).RunModal(new PopupMenu(Items([]), 4, 3)).Chosen);    // the rule picks nothing
    }

    [Fact]
    public void Two_items_on_one_letter_are_refused()
    {
        Assert.Throws<ArgumentException>(() => new PopupMenu([new("_Copy", "", () => { }), new("_Cut", "", () => { })], 0, 0));
    }
}
