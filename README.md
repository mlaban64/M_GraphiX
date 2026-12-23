# M_GraphiX

`M_GraphiX` is a small Ada graphics library for Windows 11 with a C backend
(`gfxlib_win11.c` / `gfxlib_win11.h`) built on Win32/GDI. It provides:

- A fixed-size window whose client area is rendered through an off-screen
  32-bpp back buffer.
- Low-level drawing primitives: pixels, lines, strings, packed-image blits,
  color selection and clearing.
- Convenience pixel routines that can maintain an Ada-side frame buffer and
  save it as an ASCII PPM (`P3`) image.
- Simple keyboard and mouse event handling.

The Ada public interface is the package `M_GraphiX` in `src/m_graphix.ads`.

---

## Table of Contents

- [Requirements](#requirements)
- [Project Layout](#project-layout)
- [Building](#building)
- [Using the Library](#using-the-library)
- [Rendering Model and Conventions](#rendering-model-and-conventions)
- [Function Quick Reference](#function-quick-reference)
- [Ada API Reference](#ada-api-reference)
  - [Types and Variables](#types-and-variables)
  - [Window and Image Buffer](#window-and-image-buffer)
  - [Convenience Pixel Routines](#convenience-pixel-routines)
  - [Low-Level Window and Drawing Routines](#low-level-window-and-drawing-routines)
  - [Event Handling](#event-handling)
  - [Additional Backend Routines](#additional-backend-routines)
- [C Backend Reference](#c-backend-reference)
- [Performance Guidance](#performance-guidance)
- [Implementation Notes and Known Limitations](#implementation-notes-and-known-limitations)
- [License](#license)

---

## Requirements

- Windows 11 (the backend uses Win32/GDI and `SetProcessDPIAware`).
- GNAT / Alire. The project is configured for `x86_64` Windows.
- Link the final executable with `gdi32` (the provided GPR adds `-lgdi32`).
- Only `Kernel32`, `User32` and `Gdi32` are used by the C backend.

The crate metadata in `alire.toml` declares version `0.1.0-dev` and license
`GPL-3.0-or-later`.

---

## Project Layout

| Path | Purpose |
| --- | --- |
| `src/m_graphix.ads` | Ada public specification and C imports/exports |
| `src/m_graphix.adb` | Ada implementation (wrappers, convenience routines, PPM writer) |
| `src/gfxlib_win11.c` | Win32/GDI implementation of the graphics backend |
| `src/gfxlib_win11.h` | C backend interface |
| `m_graphix.gpr` | Library project (static library) |
| `alire.toml` | Alire crate manifest |
| `bench/bench_main.adb` | Benchmark program for open/fill/close performance |
| `bench/bench.gpr` | Benchmark project |
| `config/` | Alire-generated configuration (ignored by git) |
| `doc/` | Generated documentation directory (ignored by git) |

---

## Building

With Alire installed:

```sh
alr build
```

Or directly with GPRbuild:

```sh
gprbuild -P m_graphix.gpr
```

The project builds a static library in `lib/` with object files in `obj/`.

To build the benchmark (which also verifies linking an executable against the
library):

```sh
alr exec -- gprbuild -P bench/bench.gpr
```

Run the generated `bench_main.exe` from the build output directory. The
benchmark accepts an optional iteration count as its first argument
(default is 3).

---

## Using the Library

### With a GPR project

Add a `with` clause to your project:

```ada
with "path/to/M_GraphiX/m_graphix.gpr";

project My_App is
   for Source_Dirs use ("src");
   for Main use ("main.adb");
   for Languages use ("Ada", "C");
end My_App;
```

Ensure the final executable is linked with `gdi32` if your consumer project
does not automatically propagate the library's linker options. The provided
`m_graphix.gpr` includes:

```ada
package Linker is
   for Linker_Options use ("-lgdi32");
end Linker;
```

### Minimal low-level example

```ada
with M_GraphiX; use M_GraphiX;

procedure Low_Level_Demo is
   Event : Character;
begin
   GfxLib_OpenWindow (640, 480, "M_GraphiX demo");

   GfxLib_SetClearWindow_Color (16, 16, 32);
   GfxLib_ClearWindow;

   GfxLib_SetColor (255, 200, 0);
   GfxLib_DrawLine (20, 20, 620, 460);
   GfxLib_DrawString (20, 60, "Hello, M_GraphiX!");

   GfxLib_FlushWindow;

   loop
      Event := GfxLib_WaitForEvent;
      exit when Event = Character'Val (27)   --  Escape
        or else Event = Character'Val (0);   --  non-character key or closed
   end loop;

   GfxLib_CloseWindow;
end Low_Level_Demo;
```

### Buffered image and PPM example

```ada
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with M_GraphiX;              use M_GraphiX;

procedure Buffered_Demo is
   Event : Character;
begin
   Open_Image_Window
     (320, 240, True,
      To_Unbounded_String ("M_GraphiX buffered"));

   for Y in 0 .. 239 loop
      for X in 0 .. 319 loop
         Set_Pixel_With_Buffer_No_Flush (X, Y, X mod 256, Y mod 256, 128);
      end loop;
   end loop;

   GfxLib_FlushWindow;
   Save_Image (To_Unbounded_String ("buffered_demo.ppm"));

   loop
      Event := GfxLib_WaitForEvent;
      exit when Event = Character'Val (27)
        or else Event = Character'Val (0);
   end loop;

   GfxLib_CloseWindow;
end Buffered_Demo;
```

---

## Rendering Model and Conventions

- **Coordinate system:** client-area pixels, origin `(0, 0)` at the top-left.
  `x` increases to the right and `y` increases downward. Valid coordinates
  for a window of `XRes x YRes` are `0 .. XRes - 1` and `0 .. YRes - 1`.
- **Back buffer:** drawing is rendered into an off-screen top-down 32-bpp DIB
  section. Nothing appears on screen until `GfxLib_FlushWindow` is called (or
  an event procedure flushes implicitly). `WM_PAINT` repaints from the back
  buffer, so the picture survives moving, covering, and minimizing the window.
- **Flushing:** `GfxLib_FlushWindow` blits only the modified (dirty) rectangle
  to the window. It does not block until the desktop compositor presents the
  frame.
- **Window style:** fixed-size overlay window with caption, system menu and
  minimize button; it is not resizable. Requested width and height describe
  the client area, not the outer window frame. The process is made DPI-aware.
- **Default colors:** foreground white `(255, 255, 255)`, background black
  `(0, 0, 0)`, clear-window color black `(0, 0, 0)`. The back buffer is filled
  with the clear-window color when the window is opened.
- **Color components:** the C backend masks each component with `0xFF`.
  The Ada buffered routines instead validate `0 .. 255` and raise
  `Constraint_Error` outside that range.
- **Ada image buffer:** `Gfx_Main_Image` is a separate Ada-side pixel buffer.
  It is allocated only by `Open_Image_Window` when `Create_Buffer = True`,
  initialized to the clear color (black), and freed when a new window is
  opened, when `GfxLib_CloseWindow` is called, or when a closed window is
  observed by the event routines. Pixel writes (`GfxLib_SetPixel` and
  `Set_Pixel*`) and `GfxLib_ClearWindow` are mirrored into it when it exists.
  Lines, rendered text and `GfxLib_Blit_RGB` are not mirrored.
- **Window closure:** clicking the window's close button destroys the window
  and makes subsequent backend drawing calls no-ops. `GfxLib_WaitForEvent`
  then returns character `0`; use `GfxLib_Window_Open` to distinguish a closed
  window from a non-character key.

---

## Function Quick Reference

| Routine | Purpose | Flushes? | Updates `Gfx_Main_Image`? |
| --- | --- | --- | --- |
| `Open_Image_Window` | Open/reopen window and optionally allocate image buffer | Initial present only | Allocates and initializes it |
| `Save_Image` | Save image buffer as PPM P3 | No | No |
| `Set_Pixel` | Draw one pixel and flush | Yes | Yes, if buffer exists and in bounds |
| `Set_Pixel_No_Flush` | Draw one pixel without flush | No | Yes, if buffer exists and in bounds |
| `Set_Pixel_With_Buffer` | Validate, draw pixel and flush | Yes | Yes (required) |
| `Set_Pixel_With_Buffer_No_Flush` | Validate and draw pixel without flush | No | Yes (required) |
| `Set_Pixel_With_Buffer_Radiance` | Draw radiance pixel and flush | Yes | Yes (required) |
| `Set_Pixel_With_Buffer_Radiance_No_Flush` | Draw radiance pixel without flush | No | Yes (required) |
| `GfxLib_OpenWindow` | Open raw window | Initial present only | Frees stale buffer; does not allocate |
| `GfxLib_CloseWindow` | Close window and release resources | No | Frees and sets `null` |
| `GfxLib_SetPixel` | Draw pixel with current foreground color | No | Yes, if buffer exists and in bounds |
| `GfxLib_DrawLine` | Draw line with GDI | No | No |
| `GfxLib_DrawString` | Draw ANSI text with GDI | No | No |
| `GfxLib_DrawText` | Draw white text with GDI | No | No |
| `GfxLib_SetColor` | Set foreground color | No | Tracks color for mirroring |
| `GfxLib_SetBackColor` | Set GDI background color | No | No |
| `GfxLib_ClearWindow` | Fill window with clear-window color | No | Yes, if buffer exists |
| `GfxLib_SetClearWindow_Color` | Set clear-window color | No | Tracks color for mirroring |
| `GfxLib_FlushWindow` | Present dirty rectangle to window | Yes | No |
| `GfxLib_CheckEvent_Waiting` | Poll for event (non-consuming) | Flushes | Frees buffer if window closed |
| `GfxLib_WaitForEvent` | Block for and consume an event | Flushes | Frees buffer if window closed |
| `GfxLib_Window_Open` | Query whether window is open | No | No |
| `GfxLib_Blit_RGB` | Copy packed 32-bit pixels into back buffer | No | No |

---

## Ada API Reference

All public declarations below belong to package `M_GraphiX`.

### Types and Variables

#### `Gfx_Byte`

```ada
type Gfx_Byte is private;
```

A color component value. The private representation is an integer type with
range `0 .. 255`. Used inside `Gfx_Pixel` and the frame buffer; users do not
need to construct values directly.

#### `Gfx_Pixel`

```ada
type Gfx_Pixel is private;
```

A pixel color with red, green and blue components stored as `Gfx_Byte`.
Private; accessed internally by the frame-buffer routines.

#### `Gfx_Image`

```ada
type Gfx_Image (X_Max, Y_Max : Integer) is private;
```

A constrained frame-buffer type. Its private representation is a record with:

- `ImageBuffer : GfxBuffer (0 .. X_Max, 0 .. Y_Max)` (pixel storage)
- `XRes, YRes : Integer` (image dimensions)

The discriminants are the maximum zero-based coordinates, so a `W x H` image
is allocated as `Gfx_Image (W - 1, H - 1)`. The type is private; users normally
interact with it through `Gfx_Main_Image`, the pixel routines and `Save_Image`.

#### `Gfx_Image_Access`

```ada
type Gfx_Image_Access is access Gfx_Image;
```

Access type used by `Gfx_Main_Image` and by `Ada.Unchecked_Deallocation` in
the implementation.

#### `Gfx_Main_Image`

```ada
Gfx_Main_Image : Gfx_Image_Access := null;
```

Pointer to the current Ada-side frame buffer. It is assigned by
`Open_Image_Window` when `Create_Buffer` is `True`; when `Create_Buffer` is
`False` it is set to `null`. It is not allocated by `GfxLib_OpenWindow`, and
it is freed by `GfxLib_CloseWindow`, by a fresh `GfxLib_OpenWindow`, by
`Open_Image_Window` before reallocation, and by the event routines when they
detect that the window has been closed.

#### `X_Click`, `Y_Click`, `Button_Click`

```ada
X_Click, Y_Click, Button_Click : Integer := -1;
```

Mouse state exported to the C backend (`x_click`, `y_click`, `button_click`).
They are updated only by `GfxLib_WaitForEvent`:

- After a mouse click: `X_Click` and `Y_Click` are the client-area click
  coordinates, and `Button_Click` is the button number:
  `1 = left`, `2 = middle`, `3 = right`.
- After a key press: all three are set to `-1`.

They default to `-1` before the first event.

---

### Window and Image Buffer

#### `Open_Image_Window`

```ada
procedure Open_Image_Window
  (XRes, YRes    : in Integer;
   Create_Buffer : in Boolean;
   Win_Title     : in Unbounded_String);
```

Opens the graphics window and, optionally, allocates a matching Ada-side frame
buffer.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `XRes` | `in Integer` | Client-area width in pixels; values below `1` are clamped to `1` |
| `YRes` | `in Integer` | Client-area height in pixels; values below `1` are clamped to `1` |
| `Create_Buffer` | `in Boolean` | If `True`, allocate `Gfx_Main_Image` as `Gfx_Image (W - 1, H - 1)` and record `W`/`H` in it; if `False`, `Gfx_Main_Image` is set to `null` |
| `Win_Title` | `in Unbounded_String` | Window title, converted with `To_String`; the Ada wrapper supplies a NUL-terminated copy to C |

**Behavior**

- Clamps width/height to at least `1` and stores the effective `W` and `H`.
- If a window is already open, closes it with `GfxLib_CloseWindow` first, so
  the new window always has the requested dimensions and the old image buffer
  is released.
- Calls `GfxLib_OpenWindow (W, H, To_String (Win_Title))`.
- Frees any `Gfx_Main_Image` left over from a previously destroyed window.
- If `Create_Buffer` is `True`, allocates a new `Gfx_Image (W - 1, H - 1)`,
  records `XRes = W` and `YRes = H`, and initializes every pixel to the
  current clear-window color (black after opening a fresh window).
- If `Create_Buffer` is `False`, `Gfx_Main_Image` remains `null`.

**Preconditions and exceptions**

- The C backend prints a diagnostic and calls `exit (1)` if window class,
  window creation or back-buffer creation fails.
- Memory allocation failure can raise `Storage_Error`.

---

#### `Save_Image`

```ada
procedure Save_Image (File_Path : in Unbounded_String);
```

Writes the pixels in `Gfx_Main_Image` to an ASCII Portable PixMap (`P3`)
file.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `File_Path` | `in Unbounded_String` | Output file path |

**Behavior**

Creates/truncates the file, writes:

```text
P3
<XRes>
<YRes>
255
```

Then writes every pixel in row-major order (`y = 0` to `YRes - 1`, then
`x = 0` to `XRes - 1`) as three decimal values `r g b` in `0 .. 255`, one
pixel per line, with an extra blank line after each image row. The file is
valid PPM P3 (whitespace is insignificant between samples).

`Standard_Output` is restored and the file is closed both on the normal path
and when an exception occurs after redirection.

**Preconditions and exceptions**

- Raises `Constraint_Error` (with message) if `Gfx_Main_Image` is `null`.
- Uses `Ada.Text_IO.Create` and can raise `Name_Error`, `Use_Error`, or other
  `IO_Exceptions`.
- If writing fails, the file is closed (any close error during cleanup is
  ignored) and the original exception is re-raised.

**Notes**

- Saves only the Ada-side buffer, not the live Win32 window contents.
- Pixels written through low-level pixel calls and `GfxLib_ClearWindow` are
  mirrored into the buffer; lines, rendered strings and `GfxLib_Blit_RGB` are
  not.
- The output is uncompressed ASCII; it can be much larger than a binary PPM.

---

### Convenience Pixel Routines

These routines combine backend pixel drawing with updates to the Ada frame
buffer. `No_Flush` variants leave presentation to a later
`GfxLib_FlushWindow`; the normal variants flush immediately after each pixel.

#### `Set_Pixel_With_Buffer`

```ada
procedure Set_Pixel_With_Buffer (x, y, r, g, b : in Integer);
```

Sets one pixel on the window/back buffer and in `Gfx_Main_Image`, then flushes
the window (equivalent to `Set_Pixel_With_Buffer_No_Flush` followed by
`GfxLib_FlushWindow`).

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x`, `y` | `in Integer` | Pixel coordinates; must be `0 .. XRes - 1`, `0 .. YRes - 1` |
| `r`, `g`, `b` | `in Integer` | Color components; must be `0 .. 255` |

**Exceptions / preconditions**

- Raises `Constraint_Error` (with message) if `Gfx_Main_Image` is `null`.
- Raises `Constraint_Error` if `(x, y)` is outside the image buffer.
- Raises `Constraint_Error` if any color component is outside `0 .. 255`.
- Validation happens before any drawing call, so an invalid call does not
  partially update the window or buffer.

**Notes**

- Because it processes one pixel and flushes per call, this is the slowest
  convenience routine. For batches use
  `Set_Pixel_With_Buffer_No_Flush` + `GfxLib_FlushWindow`, or the low-level
  `GfxLib_SetPixel` path.

---

#### `Set_Pixel_With_Buffer_No_Flush`

```ada
procedure Set_Pixel_With_Buffer_No_Flush (x, y, r, g, b : in Integer);
```

Validates the buffer/coordinates/colors, sets the foreground color, plots one
pixel through the backend and mirrors it into `Gfx_Main_Image`. Does not call
`GfxLib_FlushWindow`.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x`, `y` | `in Integer` | Pixel coordinates within the Ada image buffer |
| `r`, `g`, `b` | `in Integer` | Color components `0 .. 255` |

**Exceptions / preconditions**

Same as `Set_Pixel_With_Buffer` (raises `Constraint_Error` with a descriptive
message for a null buffer, out-of-range coordinates, or out-of-range color
components).

**Notes**

After a batch, call `GfxLib_FlushWindow` (or perform an event wait/check,
which flushes internally) to present the pixels.

---

#### `Set_Pixel_With_Buffer_Radiance`

```ada
procedure Set_Pixel_With_Buffer_Radiance
  (x, y : in Integer; r, g, b : in Float);
```

Convenience variant taking `0.0 .. 1.0` radiance values instead of integer
bytes. Converts each component to a byte and calls
`Set_Pixel_With_Buffer_No_Flush`, then flushes the window.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x`, `y` | `in Integer` | Pixel coordinates within the Ada image buffer |
| `r`, `g`, `b` | `in Float` | Radiance values; expected range `0.0 .. 1.0` |

**Conversion**

For each component `v`:

- `NaN` maps to `0`.
- `v <= 0.0` (including negative infinity) maps to `0`.
- `v >= 1.0` (including positive infinity) maps to `255`.
- Otherwise the value is `Float'Floor (0.5 + v * 255.0)`, rounded to the
  nearest byte in `0 .. 255`.

**Exceptions / preconditions**

- Raises `Constraint_Error` for a null buffer or out-of-range coordinates.
- Non-finite and extreme values do not cause conversion overflow because they
  are handled by the comparisons above.

---

#### `Set_Pixel_With_Buffer_Radiance_No_Flush`

```ada
procedure Set_Pixel_With_Buffer_Radiance_No_Flush
  (x, y : in Integer; r, g, b : in Float);
```

Same radiance conversion as `Set_Pixel_With_Buffer_Radiance`, but does not
flush the window. Call `GfxLib_FlushWindow` after a batch.

**Parameters and exceptions**

Same as `Set_Pixel_With_Buffer_Radiance`.

---

#### `Set_Pixel`

```ada
procedure Set_Pixel (x, y, r, g, b : in Integer);
```

Sets one pixel on the window/back buffer to the specified color, mirrors it
into `Gfx_Main_Image` when that buffer exists and the coordinate is within it,
and flushes immediately.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x`, `y` | `in Integer` | Pixel coordinates; out-of-range coordinates are ignored by the backend and mirroring |
| `r`, `g`, `b` | `in Integer` | Color components; each is masked to its low 8 bits (`& 0xFF`) |

**Behavior / exceptions**

Equivalent to `Set_Pixel_No_Flush` + `GfxLib_FlushWindow`. No Ada exception is
raised for out-of-range coordinates or components. If no window is open (or
it has been closed), the backend calls are no-ops.

**Notes**

Calling this per pixel performs one flush per pixel. For bulk drawing prefer
`GfxLib_SetColor` once, `GfxLib_SetPixel` per pixel, and one
`GfxLib_FlushWindow`.

---

#### `Set_Pixel_No_Flush`

```ada
procedure Set_Pixel_No_Flush (x, y, r, g, b : in Integer);
```

Sets the current foreground color and plots one pixel, without flushing.
Mirrors the pixel into `Gfx_Main_Image` when present and in bounds.

**Parameters**

Same as `Set_Pixel`; color components are masked to 8 bits and out-of-range
coordinates are ignored by the backend/mirroring.

**Notes**

Call `GfxLib_FlushWindow` when the batch is complete.

---

### Low-Level Window and Drawing Routines

These routines wrap or import the C backend functions in `gfxlib_win11.c`.
String-taking wrappers convert Ada strings to properly NUL-terminated C
strings automatically.

#### `GfxLib_OpenWindow`

```ada
procedure GfxLib_OpenWindow
  (XRes, YRes : in Integer; Win_Title : String);
```

Opens the Win32 graphics window directly.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `XRes` | `in Integer` | Client-area width in pixels; values `< 1` are clamped to `1` by the backend |
| `YRes` | `in Integer` | Client-area height in pixels; values `< 1` are clamped to `1` by the backend |
| `Win_Title` | `in String` | Window title; converted internally to a NUL-terminated C string |

**Behavior**

- Registers the `GfxLibWin11Window` window class, creates a fixed-size window
  whose client area is `XRes x YRes`, and creates a top-down 32-bpp DIB back
  buffer.
- On a fresh open, initializes colors: foreground white, background black,
  clear-window color black; fills the back buffer with the clear color and
  shows the window (forcing an initial `WM_PAINT` blit).
- On a fresh open, frees any previous `Gfx_Main_Image` and resets the Ada-side
  tracked colors.
- Resets pending events and the closed flag.
- Does not allocate `Gfx_Main_Image`.

**Behavior when already open / after close**

- If a window is already open/ready, the backend returns silently. The Ada
  wrapper then does not free `Gfx_Main_Image` and does not reset tracked
  colors, because the existing window's state is unchanged.
- If the previous window was closed by the user (close button), the backend
  cleans it up and opens a new one; the wrapper treats this as a fresh open.

**Errors**

On failure to register the class, create the window, or create the back
buffer, the C backend writes an error to `stderr` and calls `exit (1)`.

**Notes**

- An empty Ada string produces an empty window title (the C fallback title is
  used only if the C pointer is `NULL`).

---

#### `GfxLib_CloseWindow`

```ada
procedure GfxLib_CloseWindow;
```

Closes the graphics window, releases backend resources and frees
`Gfx_Main_Image`.

**Behavior**

- If a window exists, releases the cached window DC, destroys the window, and
  pumps pending messages.
- Deletes the memory DC, back-buffer bitmap and pen; resets backend state
  (`gfxlib_ready = 0`, clears pointers and dirty state).
- Frees `Gfx_Main_Image` and sets it to `null`.
- Idempotent: safe to call when already closed or after the user clicked the
  close button.

**Notes**

Drawing calls made after closing have no effect in the backend (they return
early). Buffered Ada pixel routines will raise `Constraint_Error` because
`Gfx_Main_Image` is `null` after closing.

---

#### `GfxLib_SetPixel`

```ada
procedure GfxLib_SetPixel (x, y : in Integer);
```

Plots one pixel into the back buffer using the current foreground color and
mirrors it into `Gfx_Main_Image` when present and within the image bounds.
Does not flush.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x`, `y` | `in Integer` | Pixel coordinates; out-of-range values are ignored |

**Behavior**

Writes directly into the DIB pixel memory (or falls back to `SetPixelV` if no
pixel pointer), marks the pixel dirty, and copies the masked current
foreground color into the Ada image buffer if one exists and the coordinate
is within `0 .. X_Max`, `0 .. Y_Max`. If the window is not ready or closed,
the backend does nothing. No exception is raised.

**See also:** `GfxLib_SetColor`, `GfxLib_FlushWindow`, `Set_Pixel_No_Flush`.

---

#### `GfxLib_DrawLine`

```ada
procedure GfxLib_DrawLine (x1, y1, x2, y2 : in Integer);
```

Draws a line from `(x1, y1)` to `(x2, y2)` in the current foreground color
into the back buffer. Does not flush.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x1`, `y1` | `in Integer` | Start coordinates |
| `x2`, `y2` | `in Integer` | End coordinates |

**Behavior**

Creates/updates a GDI cosmetic pen (`PS_SOLID`, width `0`) lazily when the
foreground color has changed, draws with `MoveToEx`/`LineTo` on the memory DC,
and marks the line's bounding box (with 1-pixel padding) dirty. Coordinates
outside the back buffer are clipped by GDI/the dirty tracker. If the window is
not ready, does nothing.

**Notes**

Call `GfxLib_FlushWindow` to present the line. Lines are rendered by GDI in
the window back buffer and are not mirrored in `Gfx_Main_Image`.

---

#### `GfxLib_DrawString`

```ada
procedure GfxLib_DrawString (x, y : in Integer; Text_String : in String);
```

Draws a string in the current foreground color into the back buffer using the
default GUI font. Does not flush.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x`, `y` | `in Integer` | Position of the first character; `y` is the **text baseline** |
| `Text_String` | `in String` | Text to draw; the Ada wrapper converts it to a NUL-terminated C string |

**Behavior**

Uses `SetTextColor` with the current foreground color and `TextOutA` with
transparent background mode. Marks an estimated dirty rectangle based on
`GetTextExtentPoint32A` (falling back to an 8-pixel-per-character estimate if
extent measurement fails). Empty strings are no-ops. If the window is not
ready, does nothing. The temporary C string is always freed, including on
exception.

**Notes**

- Baseline semantics match X11 `XDrawString`: glyphs extend above `y`;
  descenders extend slightly below it.
- Uses the ANSI `TextOutA` API and default GUI font; it is not a UTF-8 or
  Unicode text renderer.
- Rendered glyphs are not mirrored in `Gfx_Main_Image`.

---

#### `GfxLib_DrawText`

```ada
procedure GfxLib_DrawText (x, y : in Integer; Text_String : in String);
```

Draws a string in **white** into the back buffer. Retained for compatibility
with the original X11 backend.

**Parameters**

Same as `GfxLib_DrawString`; `y` is the text baseline.

**Behavior**

Sets the foreground color to white `(255, 255, 255)` and then draws with
`GfxLib_DrawString`. Consequently, the current foreground color (and the
Ada-side tracked foreground color) is left set to white after this call. Does
not flush.

**Notes**

Use `GfxLib_DrawString` if you need text in the current foreground color.
Rendered glyphs are not mirrored in `Gfx_Main_Image`.

---

#### `GfxLib_SetColor`

```ada
procedure GfxLib_SetColor (r, g, b : in Integer);
```

Sets the current foreground color used by subsequent pixel, line and string
drawing.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `r`, `g`, `b` | `in Integer` | Color components; each is masked with `& 0xFF` |

**Behavior**

Stores an RGB `COLORREF` in the backend and records the masked components on
the Ada side for mirroring pixels into `Gfx_Main_Image`. Pen and text color
are updated lazily by the next `gfxlib_drawline` or `gfxlib_drawstring`; pixel
plotting uses the stored foreground color immediately. No exception is raised.

**Notes**

Does not affect the clear-window color or the background color.
`GfxLib_DrawText` overrides the foreground color to white.

---

#### `GfxLib_SetBackColor`

```ada
procedure GfxLib_SetBackColor (r, g, b : in Integer);
```

Sets the current background color.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `r`, `g`, `b` | `in Integer` | Color components; each is masked with `& 0xFF` |

**Behavior**

Stores the background `COLORREF` and, if the memory DC exists, updates GDI's
background color via `SetBkColor`.

**Notes**

The backend sets text background mode to `TRANSPARENT`, and no other drawing
primitive uses the background color, so this currently has no visible effect
on rendered text or shapes. It is kept for API compatibility and does **not**
set the color used by `GfxLib_ClearWindow`.

---

#### `GfxLib_ClearWindow`

```ada
procedure GfxLib_ClearWindow;
```

Fills the entire back buffer with the clear-window color (set by
`GfxLib_SetClearWindow_Color`, initially black), marks the whole buffer dirty,
and fills `Gfx_Main_Image` with the same color when that buffer exists. Does
not flush the window to the screen.

**Behavior / notes**

- Call `GfxLib_FlushWindow` afterward to make the clear visible.
- The clear color is independent of the background color set with
  `GfxLib_SetBackColor`.
- If the window is not ready, the backend clear does nothing; the Ada buffer is
  still filled if it exists (normally a closed window has no buffer).

---

#### `GfxLib_SetClearWindow_Color`

```ada
procedure GfxLib_SetClearWindow_Color (r, g, b : in Integer);
```

Sets the color used by `GfxLib_ClearWindow`.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `r`, `g`, `b` | `in Integer` | Color components; each is masked with `& 0xFF` |

**Behavior**

Stores the clear-window `COLORREF` in the backend and records the masked
components on the Ada side for mirroring `GfxLib_ClearWindow` into
`Gfx_Main_Image`. Does not clear the window by itself and does not flush.

**See also:** `GfxLib_ClearWindow`.

---

#### `GfxLib_FlushWindow`

```ada
procedure GfxLib_FlushWindow;
```

Presents pending drawing to the window.

**Behavior**

1. Periodically (at most once every 10 ms, based on `GetTickCount`) pumps
   pending Win32 messages without blocking so the window remains responsive
   during drawing.
2. If the window, memory DC and dirty rectangle are valid, uses `BitBlt` to
   copy the dirty rectangle from the back buffer to the cached window DC.
3. Clears the dirty flag when the blit is issued.

**Notes**

- No-op if the backend is not ready, if the window is closed/destroyed, or if
  nothing has been drawn since the last flush.
- Does not wait for the desktop compositor (DWM) or vertical refresh.
- Does not modify `Gfx_Main_Image`.

---

### Event Handling

#### `GfxLib_CheckEvent_Waiting`

```ada
function GfxLib_CheckEvent_Waiting return Integer;
```

Checks whether an input event is waiting without consuming it.

**Returns**

| Value | Meaning |
| --- | --- |
| `0` | No event waiting |
| `1` | A keyboard event is pending |
| `2` | A mouse-button event is pending |

**Behavior**

Calls `GfxLib_FlushWindow` first, then, if there is no already pending event,
pumps queued Win32 messages without blocking (`PeekMessage`) until an event is
captured or the queue is empty. The event remains in the backend's single
pending slot and will be returned again by `GfxLib_WaitForEvent`.

If the result is `0` and `GfxLib_Window_Open` is `0`, any `Gfx_Main_Image`
buffer is freed (the window was closed).

**Notes**

- Does not consume the event and does not populate `X_Click`/`Y_Click`/
  `Button_Click`.
- For a key event, the actual character is not exposed by this function; use
  `GfxLib_WaitForEvent` to obtain it.
- The backend stores only one pending event; additional input messages stay
  in the Windows message queue.

---

#### `GfxLib_WaitForEvent`

```ada
function GfxLib_WaitForEvent return Character;
```

Waits for a keyboard or mouse-button event and returns it (consuming the
event).

**Returns**

| Value | Meaning |
| --- | --- |
| Character code typed | For character keys: Escape = `27`, Return = `13`, Backspace = `8`, Tab = `9`, etc. |
| `1` | Left mouse button click |
| `2` | Middle mouse button click |
| `3` | Right mouse button click |
| `0` | A non-character key (arrows, Home, End, PgUp, PgDn, Insert, Delete, F1..F12), or the window was closed/destroyed |

**Behavior**

Calls `GfxLib_FlushWindow`, then pumps messages with blocking `GetMessage`
until an event is captured or the window is closed.

- On a **key event**: sets `X_Click`, `Y_Click` and `Button_Click` to `-1` and
  returns the character code.
- On a **mouse event**: sets `X_Click`, `Y_Click` to client-area coordinates
  and `Button_Click` to `1` (left), `2` (middle) or `3` (right), and returns
  the button number as a `Character`.
- Modifier-only key presses (Shift/Ctrl/Alt alone) do not generate an event.
- When the window is closed, returns character `0` and frees any
  `Gfx_Main_Image` buffer.

**Notes**

- To distinguish a non-character key from a closed window, call
  `GfxLib_Window_Open` (returns `0` after close, `1` while open).
- Mouse coordinates are client-area pixels with the top-left origin.
- After a mouse click, `X_Click`/`Y_Click`/`Button_Click` remain set until the
  next event updates them.

---

### Additional Backend Routines

#### `GfxLib_Window_Open`

```ada
function GfxLib_Window_Open return Integer;
```

Returns `1` while the backend is ready, a window handle exists, and the window
has not been closed; returns `0` otherwise. This is the Ada binding for
`gfxlib_window_open`.

**Returns**

| Value | Meaning |
| --- | --- |
| `1` | A live, open window exists |
| `0` | No window, or the window was closed by `GfxLib_CloseWindow` or the close button |

**Notes**

Use this to distinguish a closed window from a non-character key when
`GfxLib_WaitForEvent` returns character `0`:

```ada
loop
   declare
      Event : constant Character := GfxLib_WaitForEvent;
   begin
      exit when Event = Character'Val (27);  --  Escape
      if Event = Character'Val (0) and then GfxLib_Window_Open = 0 then
         exit;                               --  window was closed
      end if;
      --  Otherwise Event = 0 means a non-character key (arrows, F-keys, ...).
   end;
end loop;
```

---

#### `GfxLib_Blit_RGB`

```ada
procedure GfxLib_Blit_RGB
  (x, y, width, height : in Integer;
   Pixels             : in System.Address;
   Source_Stride      : in Integer);
```

Copies a packed 32-bit image block into the window's back buffer at `(x, y)`.
This is the Ada binding for `gfxlib_blit_rgb`.

**Parameters**

| Name | Mode | Description |
| --- | --- | --- |
| `x`, `y` | `in Integer` | Destination top-left coordinate in the back buffer |
| `width`, `height` | `in Integer` | Source image dimensions in pixels |
| `Pixels` | `in System.Address` | Address of the first packed source pixel (pass `Data'Address` of an array of 32-bit values) |
| `Source_Stride` | `in Integer` | Distance in pixels between consecutive source rows; must be at least `width` |

**Pixel format**

DIB layout: low byte blue, then green, red, high byte ignored. On
little-endian Windows, a 32-bit value is `0xFFRRGGBB`. Each source pixel
occupies 4 bytes.

**Behavior**

- Returns immediately without doing anything if the backend is not ready, the
  pixel address is null (`System.Null_Address`), `width <= 0`, `height <= 0`,
  or `Source_Stride < width`.
- Clips negative coordinates and portions extending beyond the right or
  bottom edge of the window.
- Marks the affected region dirty but does not flush; call `GfxLib_FlushWindow`
  afterward.
- Blitted pixels are written directly to the window back buffer and are not
  mirrored in `Gfx_Main_Image`.

Example using a packed array of 32-bit values:

```ada
with Interfaces.C;
with M_GraphiX; use M_GraphiX;

procedure Blit_Demo is
   Pixels : aliased array (0 .. 3) of Interfaces.C.unsigned :=
     (0 => 16#000000FF#,   --  blue in DIB byte order (low byte B)
      1 => 16#0000FF00#,   --  green
      2 => 16#00FF0000#,   --  red
      3 => 16#00FFFFFF#);  --  white
begin
   GfxLib_Blit_RGB (10, 10, 2, 2, Pixels'Address, 2);
   GfxLib_FlushWindow;
end Blit_Demo;
```

---

## C Backend Reference

The C header `src/gfxlib_win11.h` declares the backend interface. Every
function now has an Ada binding (either direct import or Ada wrapper) with the
semantics documented above:

| C function | Ada binding | Notes |
| --- | --- | --- |
| `gfxlib_openwindow (int width, int height, char *title)` | `GfxLib_OpenWindow` | Opens a fixed-size window and back buffer |
| `gfxlib_closewindow (void)` | `GfxLib_CloseWindow` | Closes window and releases GDI/Ada resources |
| `gfxlib_setpixel (int x, int y)` | `GfxLib_SetPixel` | Draws with current foreground color and mirrors in image buffer |
| `gfxlib_blit_rgb (int x, int y, int width, int height, const unsigned int *pixels, int source_stride)` | `GfxLib_Blit_RGB` | Fast packed-image blit |
| `gfxlib_drawline (int x1, int y1, int x2, int y2)` | `GfxLib_DrawLine` | Uses current foreground color |
| `gfxlib_drawstring (int x, int y, char *string)` | `GfxLib_DrawString` | Baseline `y`; ANSI text |
| `gfxlib_drawtext (int x, int y, char *string)` | `GfxLib_DrawText` | Forces foreground to white |
| `gfxlib_setcolor (int red, int green, int blue)` | `GfxLib_SetColor` | Components masked to 8 bits |
| `gfxlib_setbackcolor (int red, int green, int blue)` | `GfxLib_SetBackColor` | Background color, inert with transparent text |
| `gfxlib_clearwindow (void)` | `GfxLib_ClearWindow` | Fills back buffer and Ada image buffer with clear-window color |
| `gfxlib_setclearwindow_color (int red, int green, int blue)` | `GfxLib_SetClearWindow_Color` | Sets clear-window color |
| `gfxlib_waitforevent (void)` | `GfxLib_WaitForEvent` | Returns `char`; updates click globals |
| `gfxlib_checkevent_waiting (void)` | `GfxLib_CheckEvent_Waiting` | Returns `0`, `1` or `2` |
| `gfxlib_window_open (void)` | `GfxLib_Window_Open` | Returns `1` while window exists/open, `0` after close |
| `gfxlib_flushwindow (void)` | `GfxLib_FlushWindow` | Blits dirty rectangle |

The C backend also references the exported integer variables `x_click`,
`y_click`, and `button_click` (exported by Ada from `X_Click`, `Y_Click`,
`Button_Click`).

---

## Performance Guidance

The library offers three fill strategies with very different costs:

1. **`GfxLib_ClearWindow` + `GfxLib_FlushWindow`** (or
   `GfxLib_SetClearWindow_Color` + `GfxLib_ClearWindow` +
   `GfxLib_FlushWindow`): fastest for filling the whole window with one color.
2. **`GfxLib_SetColor` once + `GfxLib_SetPixel` per pixel + one
   `GfxLib_FlushWindow`**: efficient for bulk per-pixel drawing, especially
   when all pixels share a color.
3. **`Set_Pixel_With_Buffer` per pixel**: slowest because it sets the color and
   flushes the window on every call. For per-pixel colors, use
   `Set_Pixel_No_Flush` (or `Set_Pixel_With_Buffer_No_Flush` if you want the
   explicit buffer validation contract) and flush periodically (for example
   every 8–16 rows).

`GfxLib_FlushWindow` internally pumps messages at most every 10 ms, so calling
it per pixel still costs a `BitBlt` per pixel even though message pumping is
rate-limited.

The benchmark in `bench/bench_main.adb` measures these strategies (open, fill,
flush/present, close) and uses `DwmFlush` to wait for presentation when
available. Build it with:

```sh
alr exec -- gprbuild -P bench/bench.gpr
```

---

## Implementation Notes and Known Limitations

### Behavior changes in this revision

- Window titles and text strings are converted to NUL-terminated C strings
  internally; callers no longer append `ASCII.NUL`.
- `Gfx_Main_Image` is now properly freed on close/reopen and on detection of a
  closed window, is initialized to black when allocated, and is set to `null`
  when `Open_Image_Window` is called with `Create_Buffer = False`.
- Buffered pixel routines validate the buffer, coordinates and color components
  before drawing and raise `Constraint_Error` with descriptive messages.
- Pixel writes and clears are mirrored into `Gfx_Main_Image`; radiance
  conversion handles `NaN`, infinities and extreme values without overflow.
- `Save_Image` now restores `Standard_Output` and closes the file on exceptions.
- `GfxLib_Window_Open` and `GfxLib_Blit_RGB` are now exposed in Ada.

### Verified implementation details

The library and benchmark were built and linked with Alire 2.1.1, GNAT
16.1.0 and GPRBUILD 26.0.0. The following implementation details are verified
against the current source:

1. **C-string safety.** `GfxLib_OpenWindow`, `GfxLib_DrawString` and
   `GfxLib_DrawText` use Ada wrappers that create NUL-terminated C copies
   (`Interfaces.C.Strings.New_String`) and free them after the backend call
   (including on exceptions). Callers pass ordinary Ada strings without
   manually appending `ASCII.NUL`.
2. **Image-buffer validation.** Buffered pixel routines raise
   `Constraint_Error` with a message if `Gfx_Main_Image` is `null`, if the
   coordinate is outside `0 .. X_Max` / `0 .. Y_Max`, or (for integer color
   variants) if a component is outside `0 .. 255`. Validation happens before
   drawing.
3. **Image-buffer lifecycle.** `Open_Image_Window` closes an existing window
   first, frees any previous buffer, and either allocates a new buffer
   initialized to the clear color or sets `Gfx_Main_Image` to `null`.
   `GfxLib_CloseWindow` frees it. `GfxLib_OpenWindow` frees a stale buffer on a
   fresh open, and `GfxLib_CheckEvent_Waiting` / `GfxLib_WaitForEvent` free it
   when they detect that the window has been closed.
4. **Buffer mirroring.** Pixel writes through `GfxLib_SetPixel`,
   `Set_Pixel_No_Flush`, `Set_Pixel`, and the buffered pixel routines update
   `Gfx_Main_Image`. `GfxLib_ClearWindow` mirrors the clear color. Lines,
   rendered text and `GfxLib_Blit_RGB` are rendered by GDI/direct DIB writes
   and are not rasterized into the Ada buffer.
5. **Radiance conversion.** `NaN` maps to `0`; values `<= 0.0` map to `0`;
   values `>= 1.0` map to `255`; otherwise `Float'Floor (0.5 + v * 255.0)` is
   used. Non-finite/huge inputs cannot overflow the integer conversion.
6. **`Save_Image` safety.** It raises `Constraint_Error` if no buffer exists,
   restores `Standard_Output`, and closes the output file even when an I/O
   exception occurs.
7. **Clear color vs. background color.** `GfxLib_ClearWindow` uses the
   clear-window color set by `GfxLib_SetClearWindow_Color`, not the background
   color set by `GfxLib_SetBackColor`. Text is drawn with a transparent
   background, so `GfxLib_SetBackColor` currently has no visible effect.
8. **Out-of-range handling.** Low-level backend routines ignore out-of-range
   pixel/line coordinates and mask color components with `0xFF`. Buffered
   routines validate and raise `Constraint_Error` instead.
9. **Events.** `GfxLib_WaitForEvent` returns `0` for both non-character keys
   and a closed window; use `GfxLib_Window_Open` to distinguish them.
   `GfxLib_CheckEvent_Waiting` does not consume events or update the click
   variables; `X_Click`, `Y_Click` and `Button_Click` are initialized to `-1`
   and updated by `GfxLib_WaitForEvent`.
10. **Close behavior.** Clicking the window's close button destroys the window
    and sets the closed flag; backend drawing calls become no-ops without
    raising exceptions. `GfxLib_CloseWindow` is still the recommended way to
    release backend GDI resources and is safe to call afterward.
11. **Blit RGB pointer type.** `GfxLib_Blit_RGB` takes `System.Address` for the
    packed source buffer; pass `Data'Address` for an array of 32-bit values.
    The function validates the address, dimensions and stride and clips to the
    window before copying.

---

## License

This project is licensed under the GNU General Public License, version 3 or
any later version (`GPL-3.0-or-later`). The full license text is provided in
the [`LICENSE`](LICENSE) file and the license identifier is also declared in
`alire.toml`.
