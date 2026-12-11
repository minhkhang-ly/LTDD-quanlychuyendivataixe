"""
Live PowerPoint MCP Server (Windows COM via pywin32).
Connects directly to the currently open Microsoft PowerPoint window
so Claude Code can read, create, and edit slides in real time.
"""

from __future__ import annotations

import os
from typing import List, Optional

import pythoncom
import win32com.client
from mcp.server.mcpserver import MCPServer

mcp = MCPServer("powerpoint-live")


def _hex_to_bgr_int(color_hex: str) -> int:
    """Convert '#RRGGBB' to PowerPoint COM BGR integer."""
    c = color_hex.strip().lstrip("#")
    if len(c) != 6:
        return 0
    r = int(c[0:2], 16)
    g = int(c[2:4], 16)
    b = int(c[4:6], 16)
    return r + (g << 8) + (b << 16)


def _get_active_presentation():
    """Attach to the currently open PowerPoint application and active presentation."""
    pythoncom.CoInitialize()
    try:
        app = win32com.client.GetActiveObject("PowerPoint.Application")
    except Exception:
        app = win32com.client.Dispatch("PowerPoint.Application")
        app.Visible = True

    if app.Presentations.Count == 0:
        pres = app.Presentations.Add()
    else:
        pres = app.ActivePresentation
    return app, pres


@mcp.tool()
def get_open_presentation_info() -> dict:
    """Get info about the currently open PowerPoint presentation and list all slides."""
    _, pres = _get_active_presentation()
    slides_summary = []
    for i in range(1, pres.Slides.Count + 1):
        slide = pres.Slides(i)
        title = ""
        try:
            if slide.Shapes.HasTitle:
                title = slide.Shapes.Title.TextFrame.TextRange.Text.strip()
        except Exception:
            pass
        slides_summary.append(
            {
                "slide_index": i,
                "title": title,
                "shape_count": slide.Shapes.Count,
            }
        )

    return {
        "name": pres.Name,
        "full_name": pres.FullName,
        "slide_count": pres.Slides.Count,
        "slide_width_pt": pres.PageSetup.SlideWidth,
        "slide_height_pt": pres.PageSetup.SlideHeight,
        "slides": slides_summary,
    }


@mcp.tool()
def get_slide_details(slide_index: int) -> dict:
    """Inspect all shapes and text on a specific slide (1-based index)."""
    _, pres = _get_active_presentation()
    slide = pres.Slides(slide_index)
    shapes = []
    for idx in range(1, slide.Shapes.Count + 1):
        sh = slide.Shapes(idx)
        text = ""
        try:
            if sh.HasTextFrame and sh.TextFrame.HasText:
                text = sh.TextFrame.TextRange.Text
        except Exception:
            pass
        shapes.append(
            {
                "shape_index": idx,
                "name": sh.Name,
                "left": round(sh.Left, 1),
                "top": round(sh.Top, 1),
                "width": round(sh.Width, 1),
                "height": round(sh.Height, 1),
                "text": text,
            }
        )
    return {"slide_index": slide_index, "shapes": shapes}


@mcp.tool()
def add_slide(
    layout_index: int = 2,
    title: str = "",
    body: str = "",
    insert_at: Optional[int] = None,
) -> dict:
    """
    Add a new slide to the currently open PowerPoint presentation.
    Common layout_index values:
      1 = Title Slide
      2 = Title and Content
      3 = Section Header
      4 = Two Content
      6 = Title Only
      7 = Blank
    """
    _, pres = _get_active_presentation()
    pos = insert_at if insert_at is not None else pres.Slides.Count + 1
    layout = pres.SlideMaster.CustomLayouts(layout_index)
    slide = pres.Slides.AddSlide(pos, layout)

    if title:
        try:
            if slide.Shapes.HasTitle:
                slide.Shapes.Title.TextFrame.TextRange.Text = title
        except Exception:
            pass

    if body:
        try:
            # Usually placeholder 2 is the body/content placeholder
            if slide.Shapes.Placeholders.Count >= 2:
                slide.Shapes.Placeholders(2).TextFrame.TextRange.Text = body
        except Exception:
            pass

    return {
        "status": "added",
        "slide_index": slide.SlideIndex,
        "total_slides": pres.Slides.Count,
    }


@mcp.tool()
def update_slide_text(
    slide_index: int,
    title: Optional[str] = None,
    body: Optional[str] = None,
) -> dict:
    """Update the title and/or body placeholder text of an existing slide (1-based)."""
    _, pres = _get_active_presentation()
    slide = pres.Slides(slide_index)

    if title is not None and slide.Shapes.HasTitle:
        slide.Shapes.Title.TextFrame.TextRange.Text = title

    if body is not None and slide.Shapes.Placeholders.Count >= 2:
        slide.Shapes.Placeholders(2).TextFrame.TextRange.Text = body

    return {"status": "updated", "slide_index": slide_index}


@mcp.tool()
def add_textbox(
    slide_index: int,
    text: str,
    left: float = 50,
    top: float = 120,
    width: float = 600,
    height: float = 100,
    font_size: int = 18,
    bold: bool = False,
    color_hex: str = "#000000",
    font_name: str = "Arial",
) -> dict:
    """Add a formatted textbox to a slide (coordinates in points)."""
    _, pres = _get_active_presentation()
    slide = pres.Slides(slide_index)
    # msoTextOrientationHorizontal = 1
    tb = slide.Shapes.AddTextbox(1, left, top, width, height)
    tr = tb.TextFrame.TextRange
    tr.Text = text
    tr.Font.Name = font_name
    tr.Font.Size = font_size
    tr.Font.Bold = -1 if bold else 0
    tr.Font.Color.RGB = _hex_to_bgr_int(color_hex)
    return {"status": "added_textbox", "slide_index": slide_index, "shape_name": tb.Name}


@mcp.tool()
def add_table(
    slide_index: int,
    rows_data: List[List[str]],
    left: float = 50,
    top: float = 140,
    width: float = 820,
    height: float = 300,
) -> dict:
    """Add a table to a slide from a 2D list of strings (first row is header)."""
    if not rows_data or not rows_data[0]:
        return {"status": "error", "message": "rows_data must be a non-empty 2D list"}

    _, pres = _get_active_presentation()
    slide = pres.Slides(slide_index)
    num_rows = len(rows_data)
    num_cols = max(len(r) for r in rows_data)
    shape = slide.Shapes.AddTable(num_rows, num_cols, left, top, width, height)
    table = shape.Table

    for r_idx, row in enumerate(rows_data, start=1):
        for c_idx, val in enumerate(row, start=1):
            cell = table.Cell(r_idx, c_idx)
            cell.Shape.TextFrame.TextRange.Text = str(val)

    return {"status": "added_table", "slide_index": slide_index, "rows": num_rows, "cols": num_cols}


@mcp.tool()
def add_image(
    slide_index: int,
    image_path: str,
    left: float = 50,
    top: float = 140,
    width: Optional[float] = None,
    height: Optional[float] = None,
) -> dict:
    """Insert an image file onto a slide."""
    abs_path = os.path.abspath(image_path)
    if not os.path.exists(abs_path):
        return {"status": "error", "message": f"File not found: {abs_path}"}

    _, pres = _get_active_presentation()
    slide = pres.Slides(slide_index)
    # LinkToFile=False (0), SaveWithDocument=True (-1)
    pic = slide.Shapes.AddPicture(
        abs_path,
        0,
        -1,
        left,
        top,
        width if width is not None else -1,
        height if height is not None else -1,
    )
    return {"status": "added_image", "slide_index": slide_index, "shape_name": pic.Name}


@mcp.tool()
def set_slide_background(slide_index: int, color_hex: str) -> dict:
    """Set a solid background color (e.g. '#0F172A') for a slide."""
    _, pres = _get_active_presentation()
    slide = pres.Slides(slide_index)
    slide.FollowMasterBackground = 0
    slide.Background.Fill.Solid()
    slide.Background.Fill.ForeColor.RGB = _hex_to_bgr_int(color_hex)
    return {"status": "updated_background", "slide_index": slide_index, "color": color_hex}


@mcp.tool()
def set_slide_notes(slide_index: int, notes: str) -> dict:
    """Set speaker notes for a slide."""
    _, pres = _get_active_presentation()
    slide = pres.Slides(slide_index)
    slide.NotesPage.Shapes.Placeholders(2).TextFrame.TextRange.Text = notes
    return {"status": "updated_notes", "slide_index": slide_index}


@mcp.tool()
def delete_slide(slide_index: int) -> dict:
    """Delete a slide by its 1-based index."""
    _, pres = _get_active_presentation()
    pres.Slides(slide_index).Delete()
    return {"status": "deleted", "remaining_slides": pres.Slides.Count}


@mcp.tool()
def save_presentation() -> dict:
    """Save the currently open PowerPoint presentation."""
    _, pres = _get_active_presentation()
    pres.Save()
    return {"status": "saved", "full_name": pres.FullName}


if __name__ == "__main__":
    mcp.run()
