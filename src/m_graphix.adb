with Ada.Text_IO;         use Ada.Text_IO;
with Ada.Integer_Text_IO; use Ada.Integer_Text_IO;
with Ada.Unchecked_Deallocation;
with Interfaces.C.Strings; use Interfaces.C.Strings;

package body M_GraphiX is

   procedure Free_Image is
      new Ada.Unchecked_Deallocation (Gfx_Image, Gfx_Image_Access);

   --  C helpers used by the Ada wrappers below. The public Ada routines with
   --  the same backend names wrap these where validation, C-string
   --  termination, resource management or buffer synchronization is needed.
   procedure C_GfxLib_OpenWindow
     (XRes, YRes : in Integer; Win_Title : in chars_ptr);
   pragma Import (Convention => C, Entity => C_GfxLib_OpenWindow,
                  External_Name => "gfxlib_openwindow");

   procedure C_GfxLib_CloseWindow;
   pragma Import (Convention => C, Entity => C_GfxLib_CloseWindow,
                  External_Name => "gfxlib_closewindow");

   procedure C_GfxLib_SetPixel (x, y : in Integer);
   pragma Import (Convention => C, Entity => C_GfxLib_SetPixel,
                  External_Name => "gfxlib_setpixel");

   procedure C_GfxLib_SetColor (r, g, b : in Integer);
   pragma Import (Convention => C, Entity => C_GfxLib_SetColor,
                  External_Name => "gfxlib_setcolor");

   procedure C_GfxLib_SetClearWindow_Color (r, g, b : in Integer);
   pragma Import (Convention => C, Entity => C_GfxLib_SetClearWindow_Color,
                  External_Name => "gfxlib_setclearwindow_color");

   procedure C_GfxLib_ClearWindow;
   pragma Import (Convention => C, Entity => C_GfxLib_ClearWindow,
                  External_Name => "gfxlib_clearwindow");

   procedure C_GfxLib_DrawString
     (x, y : in Integer; Text_String : in chars_ptr);
   pragma Import (Convention => C, Entity => C_GfxLib_DrawString,
                  External_Name => "gfxlib_drawstring");

   function C_GfxLib_CheckEvent_Waiting return Integer;
   pragma Import (Convention => C, Entity => C_GfxLib_CheckEvent_Waiting,
                  External_Name => "gfxlib_checkevent_waiting");

   function C_GfxLib_WaitForEvent return Character;
   pragma Import (Convention => C, Entity => C_GfxLib_WaitForEvent,
                  External_Name => "gfxlib_waitforevent");

   --  Last foreground and clear-window colors known to the Ada side, used to
   --  keep Gfx_Main_Image synchronized with pixel and clear operations.
   Current_FG_R     : Gfx_Byte := 255;
   Current_FG_G     : Gfx_Byte := 255;
   Current_FG_B     : Gfx_Byte := 255;
   Current_Clear_R  : Gfx_Byte := 0;
   Current_Clear_G  : Gfx_Byte := 0;
   Current_Clear_B  : Gfx_Byte := 0;

   procedure Reset_Colors is
   begin
      --  gfxlib_openwindow resets its colors to these values.
      Current_FG_R    := 255;
      Current_FG_G    := 255;
      Current_FG_B    := 255;
      Current_Clear_R := 0;
      Current_Clear_G := 0;
      Current_Clear_B := 0;
   end Reset_Colors;

   function Masked_Byte (Value : Integer) return Gfx_Byte is
   begin
      --  Matches the backend's "value & 0xFF" masking, including negatives.
      return Gfx_Byte (Value mod 256);
   end Masked_Byte;

   procedure Free_Main_Image is
   begin
      if Gfx_Main_Image /= null then
         Free_Image (Gfx_Main_Image);
      end if;
   end Free_Main_Image;

   procedure Fill_Image_Buffer (R, G, B : Gfx_Byte) is
      Img : constant Gfx_Image_Access := Gfx_Main_Image;
   begin
      if Img = null then
         return;
      end if;

      for Y in 0 .. Img.Y_Max loop
         for X in 0 .. Img.X_Max loop
            Img.ImageBuffer (X, Y) := (r => R, g => G, b => B);
         end loop;
      end loop;
   end Fill_Image_Buffer;

   procedure Check_Image_Pixel (x, y : Integer) is
      Img : constant Gfx_Image_Access := Gfx_Main_Image;
   begin
      if Img = null then
         raise Constraint_Error
           with "M_GraphiX: no image buffer allocated";
      end if;

      if x < 0 or else y < 0
        or else x > Img.X_Max or else y > Img.Y_Max
      then
         raise Constraint_Error
           with "M_GraphiX: pixel coordinate outside image buffer";
      end if;
   end Check_Image_Pixel;

   procedure Check_Color (r, g, b : Integer) is
   begin
      if r < 0 or else r > 255
        or else g < 0 or else g > 255
        or else b < 0 or else b > 255
      then
         raise Constraint_Error
           with "M_GraphiX: color component outside 0..255";
      end if;
   end Check_Color;

   function Radiance_To_Byte (Value : Float) return Gfx_Byte is
   begin
      --  NaN is not <= or >= anything; map it to 0. Infinities are caught
      --  by the comparisons below before any integer conversion.
      if Value /= Value then
         return 0;
      elsif Value <= 0.0 then
         return 0;
      elsif Value >= 1.0 then
         return 255;
      else
         return Gfx_Byte (Float'Floor (0.5 + Value * 255.0));
      end if;
   end Radiance_To_Byte;

   procedure Set_Pixel_With_Buffer_No_Flush (x, y, r, g, b : in Integer) is
   begin
      Check_Image_Pixel (x, y);
      Check_Color (r, g, b);
      --  GfxLib_SetPixel mirrors the current foreground color into
      --  Gfx_Main_Image, so this draws and updates the buffer together.
      Set_Pixel_No_Flush (x, y, r, g, b);
   end Set_Pixel_With_Buffer_No_Flush;

   procedure Set_Pixel_With_Buffer (x, y, r, g, b : in Integer) is
   begin
      Set_Pixel_With_Buffer_No_Flush (x, y, r, g, b);
      GfxLib_FlushWindow;
   end Set_Pixel_With_Buffer;

   procedure Set_Pixel_With_Buffer_Radiance_No_Flush (x, y : in Integer; r, g, b : in Float) is
   begin
      Set_Pixel_With_Buffer_No_Flush
        (x, y,
         Integer (Radiance_To_Byte (r)),
         Integer (Radiance_To_Byte (g)),
         Integer (Radiance_To_Byte (b)));
   end Set_Pixel_With_Buffer_Radiance_No_Flush;

   procedure Set_Pixel_With_Buffer_Radiance (x, y : in Integer; r, g, b : in Float) is
   begin
      Set_Pixel_With_Buffer_Radiance_No_Flush (x, y, r, g, b);
      GfxLib_FlushWindow;
   end Set_Pixel_With_Buffer_Radiance;

   procedure Set_Pixel_No_Flush (x, y, r, g, b : in Integer) is
   begin
      --  Set the pixel on the screen window, but do not present it yet.
      --  GfxLib_SetPixel also mirrors it into Gfx_Main_Image when present.
      GfxLib_SetColor (r, g, b);
      GfxLib_SetPixel (x, y);
   end Set_Pixel_No_Flush;

   procedure Set_Pixel (x, y, r, g, b : in Integer) is
   begin
      Set_Pixel_No_Flush (x, y, r, g, b);
      GfxLib_FlushWindow;
   end Set_Pixel;

   procedure GfxLib_OpenWindow (XRes, YRes : in Integer; Win_Title : String) is
      Already_Open : constant Boolean := GfxLib_Window_Open /= 0;
      Title        : chars_ptr := Null_Ptr;
   begin
      Title := New_String (Win_Title);
      begin
         C_GfxLib_OpenWindow (XRes, YRes, Title);
      exception
         when others =>
            Free (Title);
            raise;
      end;
      Free (Title);

      if not Already_Open then
         --  A fresh window invalidates any Ada-side frame buffer from a
         --  previous (possibly destroyed) window.
         Free_Main_Image;
         Reset_Colors;
      end if;
   end GfxLib_OpenWindow;

   procedure GfxLib_CloseWindow is
   begin
      C_GfxLib_CloseWindow;
      Free_Main_Image;
   end GfxLib_CloseWindow;

   procedure GfxLib_SetPixel (x, y : in Integer) is
      Img : constant Gfx_Image_Access := Gfx_Main_Image;
   begin
      C_GfxLib_SetPixel (x, y);

      if Img /= null
        and then x >= 0 and then y >= 0
        and then x <= Img.X_Max and then y <= Img.Y_Max
      then
         Img.ImageBuffer (x, y) :=
           (r => Current_FG_R, g => Current_FG_G, b => Current_FG_B);
      end if;
   end GfxLib_SetPixel;

   procedure GfxLib_DrawString (x, y : in Integer; Text_String : in String) is
      Text_Ptr : chars_ptr := Null_Ptr;
   begin
      Text_Ptr := New_String (Text_String);
      begin
         C_GfxLib_DrawString (x, y, Text_Ptr);
      exception
         when others =>
            Free (Text_Ptr);
            raise;
      end;
      Free (Text_Ptr);
   end GfxLib_DrawString;

   procedure GfxLib_DrawText (x, y : in Integer; Text_String : in String) is
   begin
      --  Compatibility behavior: force white and leave the foreground white.
      GfxLib_SetColor (255, 255, 255);
      GfxLib_DrawString (x, y, Text_String);
   end GfxLib_DrawText;

   procedure GfxLib_SetColor (r, g, b : in Integer) is
   begin
      Current_FG_R := Masked_Byte (r);
      Current_FG_G := Masked_Byte (g);
      Current_FG_B := Masked_Byte (b);
      C_GfxLib_SetColor (r, g, b);
   end GfxLib_SetColor;

   procedure GfxLib_ClearWindow is
   begin
      C_GfxLib_ClearWindow;
      Fill_Image_Buffer (Current_Clear_R, Current_Clear_G, Current_Clear_B);
   end GfxLib_ClearWindow;

   procedure GfxLib_SetClearWindow_Color (r, g, b : in Integer) is
   begin
      Current_Clear_R := Masked_Byte (r);
      Current_Clear_G := Masked_Byte (g);
      Current_Clear_B := Masked_Byte (b);
      C_GfxLib_SetClearWindow_Color (r, g, b);
   end GfxLib_SetClearWindow_Color;

   function GfxLib_CheckEvent_Waiting return Integer is
      Result : constant Integer := C_GfxLib_CheckEvent_Waiting;
   begin
      if Result = 0 and then GfxLib_Window_Open = 0 then
         Free_Main_Image;
      end if;
      return Result;
   end GfxLib_CheckEvent_Waiting;

   function GfxLib_WaitForEvent return Character is
      Result : constant Character := C_GfxLib_WaitForEvent;
   begin
      if Result = Character'Val (0) and then GfxLib_Window_Open = 0 then
         Free_Main_Image;
      end if;
      return Result;
   end GfxLib_WaitForEvent;

   procedure Open_Image_Window (XRes, YRes : in Integer; Create_Buffer : in Boolean; Win_Title : in Unbounded_String) is
      W : constant Integer := Integer'Max (1, XRes);
      H : constant Integer := Integer'Max (1, YRes);
   begin
      --  Open_Image_Window always establishes a window matching the requested
      --  size. Close a previously open window first so the backend does not
      --  silently keep the old size and so its buffer is released.
      if GfxLib_Window_Open /= 0 then
         GfxLib_CloseWindow;
      end if;

      GfxLib_OpenWindow (W, H, To_String (Win_Title));

      --  Release any buffer left over from a window closed by its X button.
      Free_Main_Image;

      if Create_Buffer then
         Gfx_Main_Image := new Gfx_Image (W - 1, H - 1);
         Gfx_Main_Image.XRes := W;
         Gfx_Main_Image.YRes := H;
         Fill_Image_Buffer (Current_Clear_R, Current_Clear_G, Current_Clear_B);
      end if;
   end Open_Image_Window;

   procedure Save_Image (File_Path : in Unbounded_String) is
      GfxFile : File_Type;
      Img     : constant Gfx_Image_Access := Gfx_Main_Image;
   begin
      if Img = null then
         raise Constraint_Error
           with "M_GraphiX: no image buffer allocated";
      end if;

      Create (GfxFile, Out_File, To_String (File_Path));

      begin
         Set_Output (GfxFile);

         Put_Line ("P3");
         Put (Img.XRes);
         New_Line;
         Put (Img.YRes);
         New_Line;
         Put_Line ("255");

         for y in 0 .. Img.YRes - 1 loop
            for x in 0 .. Img.XRes - 1 loop
               Put (Integer (Img.ImageBuffer (x, y).r), 4);
               Put (Integer (Img.ImageBuffer (x, y).g), 4);
               Put (Integer (Img.ImageBuffer (x, y).b), 4);
               New_Line;
            end loop;
            New_Line;
         end loop;
      exception
         when others =>
            Set_Output (Standard_Output);
            if Is_Open (GfxFile) then
               begin
                  Close (GfxFile);
               exception
                  when others =>
                     null;
               end;
            end if;
            raise;
      end;

      Set_Output (Standard_Output);
      Close (GfxFile);
   end Save_Image;

end M_GraphiX;
