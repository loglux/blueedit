namespace Tui;

/// <summary>
/// A menu that opens where it is asked to (the right-click menu): the items of <see cref="MenuItem"/>, drawn as the
/// menu bar's drop-downs are. Arrows and Home/End move, Enter or an item's letter picks it, Esc or a click outside
/// closes it; the mouse lights and picks items. <see cref="Chosen"/> is the item picked, run by whoever opened it, so
/// the item works on what is there once the menu has gone.
/// </summary>
public sealed class PopupMenu : Modal
{
    readonly IReadOnlyList<MenuItem> _items;
    readonly int _x, _y;
    int _item;
    Rect _box;

    public MenuItem? Chosen { get; private set; }

    /// <param name="x">The screen column it opens at (a mouse click's), moved left when it would not fit.</param>
    /// <param name="y">The row of its top frame; above that row instead when the menu would not fit below.</param>
    public PopupMenu(IReadOnlyList<MenuItem> items, int x, int y)
    {
        if (items.Count == 0 || items.All(i => i.IsSeparator)) throw new ArgumentException("A menu needs an item");
        // as MenuBar: two items on one letter would make the second unreachable by keys
        var dup = items.Where(i => i.Hotkey != '\0').GroupBy(i => i.Hotkey).FirstOrDefault(g => g.Count() > 1);
        if (dup != null) throw new ArgumentException($"Items share the hotkey '{dup.Key}': {string.Join(", ", dup.Select(i => i.Text))}");
        _items = items; _x = x; _y = y;
        _item = Next(-1, 1);
    }

    int Next(int from, int step)
    {
        int i = from;
        do i = (i + step + _items.Count) % _items.Count; while (_items[i].IsSeparator);
        return i;
    }

    Rect BoxFor(Screen s)
    {
        int w = MenuBar.BoxWidth(_items), h = _items.Count + 2;
        // the shadow takes two columns and a row beyond the frame
        int x = Math.Max(0, Math.Min(_x, s.Width - w - 2));
        // below the click when it fits, else above it, its bottom frame on the row over the click
        int y = _y + h + 1 <= s.Height ? _y : _y - h;
        return new Rect(x, Math.Clamp(y, 0, Math.Max(0, s.Height - h)), w, h);
    }

    protected internal override void Draw(Screen s, Theme t)
    {
        _box = BoxFor(s);
        MenuBar.DrawBox(s, t, _box, _items, _item);
    }

    int RowAt(int x, int y)
    {
        int row = y - _box.Y - 1;
        return _box.Contains(x, y) && row >= 0 && row < _items.Count && !_items[row].IsSeparator ? row : -1;
    }

    void Pick(int i) { Chosen = _items[i]; Closed = true; }

    protected internal override void Handle(InputEvent ev)
    {
        switch (ev)
        {
            case KeyInput { Key: Key.Escape }: Closed = true; return;
            case KeyInput { Key: Key.Up }: _item = Next(_item, -1); return;
            case KeyInput { Key: Key.Down }: _item = Next(_item, 1); return;
            case KeyInput { Key: Key.Home }: _item = Next(-1, 1); return;
            case KeyInput { Key: Key.End }: _item = Next(_items.Count, -1); return;
            case KeyInput { Key: Key.Enter }: Pick(_item); return;
            case KeyInput { Key: Key.Character } k when (k.Mods & ~(Mods.Shift | Mods.Alt)) == 0:
                {
                    char c = KeyboardLayout.Latin(k.Character);                 // "к" on a Russian layout is the R key
                    for (int i = 0; i < _items.Count; i++)
                        if (_items[i].Hotkey == c && !_items[i].IsSeparator) { Pick(i); return; }
                    return;
                }
            case MouseInput { Kind: MouseKind.Move or MouseKind.Drag } m:
                if (RowAt(m.X, m.Y) is var hover and >= 0) _item = hover;
                return;
            case MouseInput { Kind: MouseKind.Down } m:
                // a press on an item picks it (with either button); anywhere else closes the menu
                if (RowAt(m.X, m.Y) is var row and >= 0) Pick(row);
                else if (!_box.Contains(m.X, m.Y)) Closed = true;
                return;
            // the release of the button that opened the menu, and every other key, does nothing
        }
    }
}
