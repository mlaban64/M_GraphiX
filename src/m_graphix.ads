with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

--<summary>The GraphiX package provides basic graphics capabilities to plot into a Windows window. It also provides simple image saving
--routines and a pixel buffer structure to allow rendering without a graphical user interface</summary>
--<description>The GraphiX package is the Ada binding & extension package using gfxlib_win11.c & gfxlib_win11.h, which contain some basic
--native Windows (Win32/GDI) window routines. Drawing is rendered into an off-screen buffer and blitted to the window.
--In addition, a structure is defined to store an Image in memory and save it as a PPM-3 file.
--This structure is independent of the Windows window handling and could be used to set pixels independently
--Note that this structure only works for the SetPixel command. It does not work for drawing lines and circles and alike</description>
--<group>Utilities</group>

package M_GraphiX is

   type Gfx_Byte is private;
   --<summary>Gfx_Byte represents a color byte</summary> <description>Gfx_Byte represents a color byte</description>

   type Gfx_Pixel is private;
   --<summary>Gfx_Pixel represents a pixel color</summary> <description>Gfx_Pixel represents a pixel color</description>

   type Gfx_Image (X_Max, Y_Max : Integer) is private;
   --<summary>Gfx_Image represents a frame buffer to store images without a graphical window</summary>
   --<description>Gfx_Image represents a frame buffer to store images without a graphical window</description>

   Gfx_Main_Image : access Gfx_Image;
   --  The main image buffer pointer

   procedure Open_Image_Window (XRes, YRes : in Integer; Create_Buffer : in Boolean; Win_Title : in Unbounded_String);
--<summary>Opens the Gfx Window, as defined by the GfxLib_OpenWindow function in gfxlib_win11.c and allocates a Gfx_Image object</summary>
   --<description>Opens the Gfx Window, as defined by the GfxLib_OpenWindow function in gfxlib_win11.c</description>
   --<parameter name="XRes">The width of the window to be created</parameter>
   --<parameter name="YRes">The height of the window to be created</parameter>
   --<parameter name="Create_Buffer">if True, the procedure will reserve a frame buffer of the same size</parameter>
   --<parameter name="Win_Title">The title of the window to be created</parameter>
   --<exception>None at this moment</exception>

   procedure Save_Image (File_Path : in Unbounded_String);
   --<summary>Save the Image in the Gfx_Main_Image as PPM-P3 format</summary>
   --<description>Save the Image in the Gfx_Main_Image variable</description>
   --<parameter name="File_Path">The file path to save the image in</parameter>
   --<exception>None at this moment</exception>

   procedure Set_Pixel_With_Buffer (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color, by combining calls to the GfxLib_SetColor, GfxLib_SetPixel and GfxLib_FlushWindow functions.
   --It also sets the same pixel in the Gfx_Main_Image frame buffer</summary>
   --<description>Sets a pixel to a color, by combining calls to the GfxLib_SetColor, GfxLib_SetPixel and GfxLib_FlushWindow functions.
   --It also sets the same pixel in the Gfx_Main_Image frame buffer</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component of the color to set the pixel with</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor, GfxLib_SetPixel, GfxLib_FlushWindow</seealso>

   procedure Set_Pixel_With_Buffer_Radiance (x, y: in Integer; r, g, b: in Float);
   --<summary>Sets a pixel to a color, by combining calls to the GfxLib_SetColor, GfxLib_SetPixel and GfxLib_FlushWindow functions.
   --It also sets the same pixel in the Gfx_Main_Image frame buffer</summary>
   --<description>Sets a pixel to a color, by combining calls to the GfxLib_SetColor, GfxLib_SetPixel and GfxLib_FlushWindow functions.
   --It also sets the same pixel in the Gfx_Main_Image frame buffer</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component of the color to set the pixel with</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor, GfxLib_SetPixel, GfxLib_FlushWindow</seealso>

   procedure Set_Pixel (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color, by combining calls to the GfxLib_SetColor, GfxLib_SetPixel and GfxLib_FlushWindow functions.</summary>
   --<description>Sets a pixel to a color, by combining calls to the GfxLib_SetColor, GfxLib_SetPixel and GfxLib_FlushWindow functions.</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component of the color to set the pixel with</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor, GfxLib_SetPixel, GfxLib_FlushWindow</seealso>

   procedure Set_Pixel_No_Flush (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color, by combining calls to the GfxLib_SetColor and GfxLib_SetPixel functions.
   --It does NOT present the pixel; call GfxLib_FlushWindow when a batch is complete</summary>
   --<description>Sets a pixel to a color without flushing the window buffer.
   --This makes it possible to plot a row or a band of pixels and present them with a single GfxLib_FlushWindow</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component of the color to set the pixel with</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_FlushWindow</seealso>

   procedure Set_Pixel_With_Buffer_No_Flush (x, y, r, g, b : in Integer);
   --<summary>Sets a pixel to a color, by combining calls to the GfxLib_SetColor and GfxLib_SetPixel functions.
   --It also sets the same pixel in the Gfx_Main_Image frame buffer, but does NOT present the pixel</summary>
   --<description>Sets a pixel to a color and stores it in the frame buffer without flushing the window buffer.
   --Call GfxLib_FlushWindow when a batch is complete</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red component of the color to set the pixel with</parameter>
   --<parameter name="g">The Green component of the color to set the pixel with</parameter>
   --<parameter name="b">The Blue component of the color to set the pixel with</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_FlushWindow</seealso>

   procedure Set_Pixel_With_Buffer_Radiance_No_Flush (x, y: in Integer; r, g, b: in Float);
   --<summary>Sets a pixel to a 0.0 .. 1.0 radiance, by combining calls to the GfxLib_SetColor and GfxLib_SetPixel functions.
   --It also sets the same pixel in the Gfx_Main_Image frame buffer, but does NOT present the pixel</summary>
   --<description>Sets a pixel to a 0.0 .. 1.0 radiance, clipped to 0 .. 255 and stored in the frame buffer,
   --without flushing the window buffer. Call GfxLib_FlushWindow when a batch is complete</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<parameter name="r">The Red radiance of the pixel to be set</parameter>
   --<parameter name="g">The Green radiance of the pixel to be set</parameter>
   --<parameter name="b">The Blue radiance of the pixel to be set</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_FlushWindow</seealso>

   procedure GfxLib_OpenWindow (XRes, YRes : in Integer; Win_Title : String);
   --<summary>Opens the Gfx Window, as defined by the GfxLib_OpenWindow function in gfxlib_win11.c</summary>
   --<description>Opens the Gfx Window, as defined by the GfxLib_OpenWindow function in gfxlib_win11.c.
   --The window has a fixed client area of XRes by YRes pixels; drawing coordinates are client-area pixels</description>
   --<parameter name="XRes">The width of the window to be created</parameter>
   --<parameter name="YRes">The height of the window to be created</parameter>
   --<parameter name="Win_Title">The title of the window to be created</parameter>
   --<exception>None at this moment</exception>

   procedure GfxLib_CloseWindow;
   --<summary>Closes the Gfx Window, as defined by the gfxlib_closewindow function in gfxlib_win11.c</summary>
   --<description>Closes the Gfx Window, as defined by the gfxlib_closewindow function in gfxlib_win11.c.
   --Drawing calls made after the window has been closed have no effect</description>
   --<exception>None at this moment</exception>

   procedure GfxLib_SetPixel (x, y : in Integer);
   --<summary>Sets a pixel to the current foreground color as defined by the gfxlib_setpixel function in gfxlib_win11.c</summary>
   --<description>Sets a pixel to the current foreground color as defined by the gfxlib_setpixel function in gfxlib_win11.c</description>
   --<parameter name="x">The X coordinate of the pixel to be set</parameter>
   --<parameter name="y">The Y coordinate of the pixel to be set</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor</seealso>

   procedure GfxLib_DrawLine (x1, y1, x2, y2 : in Integer);
   --<summary>Draws a line in the current foreground color as defined by the gfxlib_drawline function in gfxlib_win11.c</summary>
   --<description>Draws a line in the current foreground color as defined by the gfxlib_drawline function in gfxlib_win11.c</description>
   --<parameter name="x1, y1">The X & Y coordinate of the starting point of the line</parameter>
   --<parameter name="x2, y2">The X & Y coordinate of the end point of the line</parameter>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetColor</seealso>

   procedure GfxLib_DrawString (x, y : in Integer; Text_String : in String);
   --<summary>Draws a string in the current foreground color as defined by the gfxlib_drawstring function in gfxlib_win11.c</summary>
   --<description>Draws a string as defined by the gfxlib_drawstring function in gfxlib_win11.c.
   --The coordinates (x, y) position the first character on the text baseline</description>

   procedure GfxLib_DrawText (x, y : in Integer; Text_String : in String);
   --<summary>Draws a string in white as defined by the gfxlib_drawtext function in gfxlib_win11.c</summary>
   --<description>Draws a string in white with (x, y) positioning the first character on the text baseline.
   --Like the original implementation, this leaves the foreground color set to white</description>
   -- to be replaced by GfxLib_DrawString with a color parameter

   procedure GfxLib_SetColor (r, g, b : in Integer);
   --<summary>Sets the current foreground color as defined by the gfxlib_setcolor function in gfxlib_win11.c</summary>
   --<description>Sets the current foreground color as defined by the gfxlib_setcolor function in gfxlib_win11.c</description>
   --<parameter name="r">The Red component of the pixel to be set</parameter>
   --<parameter name="g">The Green component of the pixel to be set</parameter>
   --<parameter name="b">The Blue component of the pixel to be set</parameter>
   --<exception>None at this moment</exception>

   procedure GfxLib_SetBackColor (r, g, b : in Integer);
   --<summary>Sets the current background color as defined by the gfxlib_setbackcolor function in gfxlib_win11.c</summary>
   --<description>Sets the current background color as defined by the gfxlib_setbackcolor function in gfxlib_win11.c</description>
   --<parameter name="r">The Red component of the pixel to be set</parameter>
   --<parameter name="g">The Green component of the pixel to be set</parameter>
   --<parameter name="b">The Blue component of the pixel to be set</parameter>
   --<exception>None at this moment</exception>

   procedure GfxLib_ClearWindow;
   --<summary>Sets all pixels to the current background color as defined by the gfxlib_clearwindow function in gfxlib_win11.c</summary>
   --<description>Sets all pixels to the current background color as defined by the gfxlib_clearwindow function in gfxlib_win11.c</description>
   --<exception>None at this moment</exception>
   --<seealso>GfxLib_SetClearWindow_Color</seealso>

   procedure GfxLib_SetClearWindow_Color (r, g, b : in Integer);
   --<summary>Sets the background color used by GfxLib_ClearWindow, as defined by the gfxlib_setclearwindow_color function in gfxlib_win11.c</summary>
   --<description>Sets the color that the next call to GfxLib_ClearWindow will fill the window with,
   --as defined by the gfxlib_setclearwindow_color function in gfxlib_win11.c</description>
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
   --The event is not consumed, so it is returned again by GfxLib_WaitForEvent</description>
   --<exception>None at this moment</exception>

   function GfxLib_WaitForEvent return Character;
   --<summary>Waits for a button or key press as defined by the gfxlib_waitforevent function in gfxlib_win11.c</summary>
   --<description>Waits for a button or key press event as defined by the gfxlib_waitforevent function in gfxlib_win11.c.
   --It returns the character being typed (Escape = 27, Return = 13, Backspace = 8), or 1, 2 or 3 in case of a mouse click.
   --Keys that do not produce a character, such as the arrow keys or the function keys, return 0, as does a closed window.
   --After a mouse click, X_Click, Y_Click and Button_Click hold the click coordinates and the button number;
   --after a key press they are set to -1</description>
   --<exception> None at this moment</exception>

   X_Click, Y_Click, Button_Click : Integer;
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

   pragma Import (Convention => C, Entity => GfxLib_OpenWindow, External_Name => "gfxlib_openwindow");
   pragma Import (Convention => C, Entity => GfxLib_CloseWindow, External_Name => "gfxlib_closewindow");
   pragma Import (Convention => C, Entity => GfxLib_SetPixel, External_Name => "gfxlib_setpixel");
   pragma Import (Convention => C, Entity => GfxLib_DrawLine, External_Name => "gfxlib_drawline");
   pragma Import (Convention => C, Entity => GfxLib_DrawString, External_Name => "gfxlib_drawstring");
   pragma Import (Convention => C, Entity => GfxLib_DrawText, External_Name => "gfxlib_drawtext");
   pragma Import (Convention => C, Entity => GfxLib_SetColor, External_Name => "gfxlib_setcolor");
   pragma Import (Convention => C, Entity => GfxLib_SetBackColor, External_Name => "gfxlib_setbackcolor");
   pragma Import (Convention => C, Entity => GfxLib_ClearWindow, External_Name => "gfxlib_clearwindow");
   pragma Import (Convention => C, Entity => GfxLib_SetClearWindow_Color, External_Name => "gfxlib_setclearwindow_color");
   pragma Import (Convention => C, Entity => GfxLib_FlushWindow, External_Name => "gfxlib_flushwindow");
   pragma Import (Convention => C, Entity => GfxLib_CheckEvent_Waiting, External_Name => "gfxlib_checkevent_waiting");
   pragma Import (Convention => C, Entity => GfxLib_WaitForEvent, External_Name => "gfxlib_waitforevent");
   pragma Export (Convention => C, Entity => X_Click, External_Name => "x_click");
   pragma Export (Convention => C, Entity => Y_Click, External_Name => "y_click");
   pragma Export (Convention => C, Entity => Button_Click, External_Name => "button_click");

end M_GraphiX;
