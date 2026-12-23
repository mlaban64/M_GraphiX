with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with System;

--<summary>The GraphiX package provides basic graphics capabilities to plot into a Windows window. It also provides simple image saving
--routines and a pixel buffer structure to allow rendering without a graphical user interface</summary>
--<description>The GraphiX package is the Ada binding & extension package using gfxlib_win11.c & gfxlib_win11.h, which contain some basic
--native Windows (Win32/GDI) window routines. Drawing is rendered into an off-screen buffer and blitted to the window.
--In addition, a structure is defined to store an Image in memory and save it as a PPM-3 file.
--This structure is independent of the Windows window handling and could be used to set pixels independently.
--Pixels and window clears are mirrored into Gfx_Main_Image when a buffer exists; line and text drawing are rendered by GDI only</description>
--<group>Utilities</group>

package M_GraphiX is

   type Gfx_Byte is private;
   --<summary>Gfx_Byte represents a color byte</summary> <description>Gfx_Byte represents a color byte</description>

   type Gfx_Pixel is private;
   --<summary>Gfx_Pixel represents a pixel color</summary> <description>Gfx_Pixel represents a pixel color</description>

   type Gfx_Image (X_Max, Y_Max : Integer) is private;
   --<summary>Gfx_Image represents a frame buffer to store images without a graphical window</summary>
   --<description>Gfx_Image represents a frame buffer to store images without a graphical window</description>

   type Gfx_Image_Access is access Gfx_Image;
   --<summary>Access type of Gfx_Image, used by Gfx_Main_Image</summary>

   Gfx_Main_Image : Gfx_Image_Access := null;
   --  The main image buffer pointer; managed by Open_Image_Window, GfxLib_CloseWindow and WaitForEvent/CheckEvent_Waiting when the window is closed

   procedure Open_Image_Window (XRes, YRes : in Integer; Create_Buffer : in Boolean; Win_Title : in Unbounded_String);
--<summary>Opens the Gfx Window and optionally allocates a Gfx_Image object</summary>
   --<description>Opens the Gfx Window, as defined by the GfxLib_OpenWindow function in gfxlib_win11.c.
   --Any previously open window is closed first. If Create_Buffer is True, any previous Gfx_Main_Image is freed and a
   --new Gfx_Image of the actual window size is allocated and initialized to black; otherwise Gfx_Main_Image is set to null</description>
   --<parameter name="XRes">The width of the window to be created; values below 1 are clamped to 1</parameter>
   --<parameter name="YRes">The height of the window to be created; values below 1 are clamped to 1</parameter>
   --<parameter name="Create_Buffer">if True, the procedure will reserve a frame buffer of the same size</parameter>
   --<parameter name="Win_Title">The title of the window to be created</parameter>
   --<exception>Storage_Error if the frame buffer cannot be allocated; the C backend exits the process if window creation fails</exception>

   procedure Save_Image (File_Path : in Unbounded_String);
   --<summary>Save the Image in the Gfx_Main_Image as PPM-P3 format</summary>
   --<description>Save the Image in the Gfx_Main_Image variable. Gfx_Main_Image must be non-null.
   --Standard_Output is restored and the file is closed even if an I/O exception occurs</description>
   --<parameter name="File_Path">The file path to save the image in</parameter>
   --<exception>Constraint_Error if no Gfx_Main_Image is allocated; Ada.IO_Exceptions from file creation/writing</exception>

   procedure Set_Pixel_With_Buffer (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color on the window and in Gfx_Main_Image, then flushes the window</summary>
   --<description>Sets a pixel by combining calls to GfxLib_SetColor and GfxLib_SetPixel, stores the same color in
   --Gfx_Main_Image, and calls GfxLib_FlushWindow</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component (0..255) of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component (0..255) of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component (0..255) of the color to set the pixel with</parameter>
   --<exception>Constraint_Error if Gfx_Main_Image is null, the coordinates are outside the image, or a color component is outside 0..255</exception>
   --<seealso>GfxLib_SetColor, GfxLib_SetPixel, GfxLib_FlushWindow, Set_Pixel_With_Buffer_No_Flush</seealso>

   procedure Set_Pixel_With_Buffer_Radiance (x, y: in Integer; r, g, b: in Float);
   --<summary>Sets a pixel from 0.0 .. 1.0 radiance values on the window and in Gfx_Main_Image, then flushes the window</summary>
   --<description>Converts radiance values to bytes (rounded and clipped), sets the pixel on the window and in the
   --Gfx_Main_Image frame buffer, and calls GfxLib_FlushWindow. NaN maps to 0; values at or below 0.0 map to 0;
   --values at or above 1.0 map to 255</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red radiance of the pixel to be set</parameter>
   --<parameter name="g">The Green radiance of the pixel to be set</parameter>
   --<parameter name="b">The Blue radiance of the pixel to be set</parameter>
   --<exception>Constraint_Error if Gfx_Main_Image is null or the coordinates are outside the image</exception>
   --<seealso>GfxLib_SetColor, GfxLib_SetPixel, GfxLib_FlushWindow</seealso>

   procedure Set_Pixel (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color and flushes the window; also mirrors the pixel into Gfx_Main_Image if present</summary>
   --<description>Sets a pixel to a color by combining calls to GfxLib_SetColor, GfxLib_SetPixel and GfxLib_FlushWindow.
   --If Gfx_Main_Image is allocated and (x, y) is within it, the same pixel is mirrored in the frame buffer</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component of the color to set the pixel with</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor, GfxLib_SetPixel, GfxLib_FlushWindow</seealso>

   procedure Set_Pixel_No_Flush (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color without flushing the window; also mirrors the pixel into Gfx_Main_Image if present</summary>
   --<description>Sets a pixel to a color without presenting it; call GfxLib_FlushWindow when a batch is complete.
   --If Gfx_Main_Image is allocated and (x, y) is within it, the same pixel is mirrored in the frame buffer</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component of the color to set the pixel with</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_FlushWindow</seealso>

   procedure Set_Pixel_With_Buffer_No_Flush (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color in Gfx_Main_Image without flushing the window</summary>
   --<description>Validates the buffer and coordinates, sets the foreground color, plots the pixel and stores the same
   --color in Gfx_Main_Image without flushing the window buffer. Call GfxLib_FlushWindow when a batch is complete</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component (0..255) of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component (0..255) of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component (0..255) of the color to set the pixel with</parameter>
   --<exception>Constraint_Error if Gfx_Main_Image is null, the coordinates are outside the image, or a color component is outside 0..255</exception>
   --<seealso>GfxLib_FlushWindow</seealso>

   procedure Set_Pixel_With_Buffer_Radiance_No_Flush (x, y: in Integer; r, g, b: in Float);
   --<summary>Sets a pixel from 0.0 .. 1.0 radiance values in Gfx_Main_Image without flushing the window</summary>
   --<description>Converts a 0.0 .. 1.0 radiance, clipped to 0 .. 255, stores it in the frame buffer, and does not flush
   --the window buffer. Call GfxLib_FlushWindow when a batch is complete</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red radiance of the pixel to be set</parameter>
   --<parameter name="g">The Green radiance of the pixel to be set</parameter>
   --<parameter name="b">The Blue radiance of the pixel to be set</parameter>
   --<exception>Constraint_Error if Gfx_Main_Image is null or the coordinates are outside the image</exception>
   --<seealso>GfxLib_FlushWindow</seealso>

   procedure GfxLib_OpenWindow (XRes, YRes : in Integer; Win_Title : String);
   --<summary>Opens the Gfx Window, as defined by the GfxLib_OpenWindow function in gfxlib_win11.c</summary>
   --<description>Opens the Gfx Window, as defined by the GfxLib_OpenWindow function in gfxlib_win11.c.
   --The window has a fixed client area of XRes by YRes pixels (values below 1 are clamped to 1); drawing coordinates are client-area pixels.
   --If the window is already open the call does nothing. Otherwise colors are reset to white foreground, black background and black clear color.
   --The title string is converted to a properly NUL-terminated C string by the Ada wrapper</description>
   --<parameter name="XRes">The width of the window to be created</parameter>
   --<parameter name="YRes">The height of the window to be created</parameter>
   --<parameter name="Win_Title">The title of the window to be created</parameter>
   --<exception>The C backend exits the process if class/window/buffer creation fails</exception>

   procedure GfxLib_CloseWindow;
   --<summary>Closes the Gfx Window and releases backend and Ada image-buffer resources</summary>
   --<description>Closes the Gfx Window, as defined by the gfxlib_closewindow function in gfxlib_win11.c, and frees
   --Gfx_Main_Image if allocated. Drawing calls made after the window has been closed have no effect</description>
   --<exception>None at this moment</exception>

   procedure GfxLib_SetPixel (x, y : in Integer);
   --<summary>Sets a pixel to the current foreground color; mirrors into Gfx_Main_Image if present</summary>
   --<description>Sets a pixel to the current foreground color as defined by the gfxlib_setpixel function in gfxlib_win11.c.
   --If Gfx_Main_Image is allocated and (x, y) is within it, the same pixel is mirrored in the frame buffer</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor</seealso>

   procedure GfxLib_DrawLine (x1, y1, x2, y2 : in Integer);
   --<summary>Draws a line in the current foreground color as defined by the gfxlib_drawline function in gfxlib_win11.c</summary>
   --<description>Draws a line in the current foreground color as defined by the gfxlib_drawline function in gfxlib_win11.c.
   --Lines are rendered by GDI into the window back buffer and are not mirrored in Gfx_Main_Image</description>
   --<parameter name="x1, y1">The X & Y coordinate of the starting point of the line</parameter>
   --<parameter name="x2, y2">The X & Y coordinate of the end point of the line</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor</seealso>

   procedure GfxLib_DrawString (x, y : in Integer; Text_String : in String);
   --<summary>Draws a string in the current foreground color as defined by the gfxlib_drawstring function in gfxlib_win11.c</summary>
   --<description>Draws a string as defined by the gfxlib_drawstring function in gfxlib_win11.c.
   --The coordinates (x, y) position the first character on the text baseline. The Ada wrapper supplies a NUL-terminated copy
   --of the string and does not mirror the rendered glyphs in Gfx_Main_Image</description>

   procedure GfxLib_DrawText (x, y : in Integer; Text_String : in String);
   --<summary>Draws a string in white as defined by the gfxlib_drawtext function in gfxlib_win11.c</summary>
   --<description>Draws a string in white with (x, y) positioning the first character on the text baseline.
   --Like the original implementation, this leaves the foreground color set to white. The Ada wrapper supplies a
   --NUL-terminated copy of the string</description>

   procedure GfxLib_SetColor (r, g, b : in Integer);
   --<summary>Sets the current foreground color as defined by the gfxlib_setcolor function in gfxlib_win11.c</summary>
   --<description>Sets the current foreground color as defined by the gfxlib_setcolor function in gfxlib_win11.c.
   --Each component is masked to its low 8 bits; pixel plotting mirrors this color into Gfx_Main_Image when present</description>
   --<parameter name="r">The Red component of the pixel to be set</parameter>
   --<parameter name="g">The Green component of the pixel to be set</parameter>
   --<parameter name="b">The Blue component of the pixel to be set</parameter>
   --<exception>None at this moment</exception>

   procedure GfxLib_SetBackColor (r, g, b : in Integer);
   --<summary>Sets the current GDI background color (text rendering uses a transparent background)</summary>
   --<description>Sets the current background color as defined by the gfxlib_setbackcolor function in gfxlib_win11.c.
   --Each component is masked to its low 8 bits. Text is rendered with a transparent background, so this does not affect
   --GfxLib_DrawString/GfxLib_DrawText in the current implementation and does not set the clear-window color</description>
   --<parameter name="r">The Red component of the pixel to be set</parameter>
   --<parameter name="g">The Green component of the pixel to be set</parameter>
   --<parameter name="b">The Blue component of the pixel to be set</parameter>
   --<exception>None at this moment</exception>

   procedure GfxLib_ClearWindow;
   --<summary>Sets all pixels to the clear-window color (also updates Gfx_Main_Image if present)</summary>
   --<description>Sets all pixels to the clear-window color as defined by the gfxlib_clearwindow function in gfxlib_win11.c.
   --If Gfx_Main_Image is allocated, its pixels are set to the same clear-window color. Call GfxLib_FlushWindow to present the clear</description>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetClearWindow_Color</seealso>

   procedure GfxLib_SetClearWindow_Color (r, g, b : in Integer);
   --<summary>Sets the color used by GfxLib_ClearWindow, as defined by the gfxlib_setclearwindow_color function in gfxlib_win11.c</summary>
   --<description>Sets the color that the next call to GfxLib_ClearWindow will fill the window with,
   --as defined by the gfxlib_setclearwindow_color function in gfxlib_win11.c. Each component is masked to its low 8 bits</description>
   --<parameter name="r">The Red component of the pixel to be set</parameter>
   --<parameter name="g">The Green component of the pixel to be set</parameter>
   --<parameter name="b">The Blue component of the pixel to be set</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_ClearWindow</seealso>

   procedure GfxLib_FlushWindow;
   --<summary>Flushes all pending drawing to the window as defined by the gfxlib_flushwindow function in gfxlib_win11.c</summary>
   --<description>Copies the changes made by all previous drawing calls to the window,
   --as defined by the gfxlib_flushwindow function in gfxlib_win11.c</description>
   --<exception>None at this moment</exception>

   function GfxLib_CheckEvent_Waiting return Integer;
   --<summary>Checks for a button or key press event as defined by the gfxlib_checkevent_waiting function in gfxlib_win11.c</summary>
   --<description>Checks for a button or key press event as defined by the gfxlib_checkevent_waiting function in gfxlib_win11.c.
   --It returns 0 in case nothing was pressed, 1 in case a keyboard event or 2 in case of a mouse click event.
   --The event is not consumed, so it is returned again by GfxLib_WaitForEvent.
   --If the window has been closed, any Gfx_Main_Image buffer is freed</description>
   --<exception>None at this moment</exception>

   function GfxLib_WaitForEvent return Character;
   --<summary>Waits for a button or key press as defined by the gfxlib_waitforevent function in gfxlib_win11.c</summary>
   --<description>Waits for a button or key press event as defined by the gfxlib_waitforevent function in gfxlib_win11.c.
   --It returns the character being typed (Escape = 27, Return = 13, Backspace = 8), or 1, 2 or 3 in case of a mouse click.
   --Keys that do not produce a character, such as the arrow keys or the function keys, return 0, as does a closed window.
   --Use GfxLib_Window_Open to distinguish those two cases. After a mouse click, X_Click, Y_Click and Button_Click hold the
   --click coordinates and button number; after a key press they are set to -1. If the window has been closed, any
   --Gfx_Main_Image buffer is freed</description>
   --<exception> None at this moment</exception>

   function GfxLib_Window_Open return Integer;
   --<summary>Returns 1 while a window exists and has not been closed, 0 otherwise</summary>
   --<description>Ada binding for the gfxlib_window_open function. Returns 1 while the backend is ready, the window handle
   --exists, and the window has not been closed (either by GfxLib_CloseWindow or by clicking the close button); returns 0 otherwise.
   --This distinguishes a closed window from a non-character key when GfxLib_WaitForEvent returns 0</description>

   procedure GfxLib_Blit_RGB
     (x, y, width, height : in Integer;
      Pixels             : in System.Address;
      Source_Stride      : in Integer);
   --<summary>Copies a packed 32-bit DIB image block into the back buffer at (x, y)</summary>
   --<description>Ada binding for the gfxlib_blit_rgb function. Pixels must point to width * source_stride 32-bit values in
   --DIB layout (low byte blue, then green, red, high byte ignored). Source_Stride is in pixels and must be at least width.
   --The source is clipped to the window; the call is a no-op if the window is not ready or the arguments are invalid.
   --The affected region is marked dirty but not flushed; call GfxLib_FlushWindow to present it</description>

   X_Click, Y_Click, Button_Click : Integer := -1;
   --  Mouse state: the client coordinates and the button number (1 = left, 2 = middle, 3 = right)
   --  of the last mouse event, or -1 after a key press. These are the x_click, y_click and
   --  button_click variables used by gfxlib_win11.c
private

   type Gfx_Byte is range 0 .. 255;

   type Gfx_Pixel is record
      r, g, b : Gfx_Byte;
   end record;

   type GfxBuffer is array (Integer range <>, Integer range <>) of Gfx_Pixel;
   --  <summary>GfxBuffer is a generic array to instantiate a frame buffer</summary>

   type Gfx_Image (X_Max, Y_Max : Integer) is record
      ImageBuffer : GfxBuffer (0 .. X_Max, 0 .. Y_Max);
      --  The frame bufferr
      XRes, YRes : Integer;
      --  The resolution of the frame bufferr
   end record;

   pragma Import (Convention => C, Entity => GfxLib_DrawLine, External_Name => "gfxlib_drawline");
   pragma Import (Convention => C, Entity => GfxLib_SetBackColor, External_Name => "gfxlib_setbackcolor");
   pragma Import (Convention => C, Entity => GfxLib_FlushWindow, External_Name => "gfxlib_flushwindow");
   pragma Import (Convention => C, Entity => GfxLib_Window_Open, External_Name => "gfxlib_window_open");
   pragma Import (Convention => C, Entity => GfxLib_Blit_RGB, External_Name => "gfxlib_blit_rgb");
   pragma Export (Convention => C, Entity => X_Click, External_Name => "x_click");
   pragma Export (Convention => C, Entity => Y_Click, External_Name => "y_click");
   pragma Export (Convention => C, Entity => Button_Click, External_Name => "button_click");

end M_GraphiX;
