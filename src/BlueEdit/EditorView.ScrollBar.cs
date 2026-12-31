using Tui;

// The scroll bar (#279): a column at the right of the area, the thumb showing which part of the document is on screen
// and how much of it. A click above or below the thumb turns a page, the thumb dragged scrolls; the caret stays where it
// was, as with the wheel. Off by default (the "scrollBar" setting, View > Scroll bar). docs/tech/editing.md
partial class EditorView
{
    bool _scrollBar;
    bool _draggingThumb;
    int _thumbGrab;       // the row of the thumb the mouse took it by

    /// <summary>The scroll bar at the right, for every file (the "scrollBar" setting).</summary>
    public bool ScrollBarOn
    {
        get => _scrollBar;
        set { if (value == _scrollBar) return; _scrollBar = value; Touch(); }
    }

    // As for line numbers, at least MinTextWidth columns stay for the text.
    int ScrollBarWidth => ScrollBarOn && Area.W - GutterWidth - 1 >= MinTextWidth ? 1 : 0;

    /// <summary>The thumb's first row and its height within a bar of <paramref name="h"/> rows.</summary>
    internal static (int Start, int Size) Thumb(int top, int total, int h)
    {
        if (h <= 0) return (0, 0);
        if (total <= h) return (0, h);
        int size = Math.Clamp((int)((long)h * h / total), 1, h);
        int start = (int)Math.Round((double)top * (h - size) / (total - h));
        return (Math.Clamp(start, 0, h - size), size);
    }

    /// <summary>The document row at the top of the area (a wrapped line counts its rows).</summary>
    internal int TopRow => _top;

    int MaxTop =>Math.Max(0, TotalRows - Math.Max(1, Area.H));

    void DrawScrollBar(Screen s)
    {
        if (ScrollBarWidth == 0) return;
        int x = Area.X + Area.W - 1, h = Area.H;
        var (start, size) = Thumb(Math.Min(_top, MaxTop), TotalRows, h);
        for (int y = 0; y < h; y++)
        {
            bool thumb = y >= start && y < start + size;
            s.Set(x, Area.Y + y, thumb ? '█' : '░', thumb ? _pal[(int)Tok.Normal] : _pal[(int)Tok.Comment]);
        }
    }

    void ScrollTo(int top)
    {
        if (ReadingView) { ScrollReading(top); return; }
        _top = Math.Clamp(top, 0, MaxTop);
    }

    // A mouse event on the bar's column, or a drag of its thumb; false when it is neither.
    bool ScrollBarMouse(MouseInput m)
    {
        if (ScrollBarWidth == 0) { _draggingThumb = false; return false; }
        int h = Area.H, y = m.Y - Area.Y;
        var (start, size) = Thumb(Math.Min(_top, MaxTop), TotalRows, h);
        if (m.Kind == MouseKind.Drag && _draggingThumb)
        {
            int free = h - size;
            if (free > 0) ScrollTo((int)Math.Round((double)(y - _thumbGrab) * MaxTop / free));
            return true;
        }
        if (m.Kind == MouseKind.Up && _draggingThumb) { _draggingThumb = false; return true; }
        bool onBar = m.X == Area.X + Area.W - 1 && y >= 0 && y < h;
        if (!onBar || m.Kind != MouseKind.Down || m.Button != 0) return false;
        int page = Math.Max(1, h - 1);
        if (y < start) ScrollTo(_top - page);
        else if (y >= start + size) ScrollTo(_top + page);
        else { _draggingThumb = true; _thumbGrab = y - start; }
        return true;
    }
}
