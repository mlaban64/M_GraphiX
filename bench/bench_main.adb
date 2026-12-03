--  Performance harness for M_GraphiX.
--
--  Measures the full lifecycle the library is normally used with:
--    1. Open_Image_Window (512 x 512, frame buffer allocated)
--    2. Fill every pixel with the same color (255, 0, 255)
--    3. GfxLib_CloseWindow
--
--  Three fill strategies are compared:
--    a) GfxLib_ClearWindow with the clear color set to the target color
--       (single full-window fill; reference for the fastest possible way)
--    b) GfxLib_SetColor once + GfxLib_SetPixel per pixel + one
--       GfxLib_FlushWindow (the efficient way to use the pixel primitive)
--    c) Set_Pixel_With_Buffer per pixel (the convenience routine; it sets
--       the color, plots the pixel and flushes the window on every call)
--
--  Every phase is timed twice:
--    - "API": Ada.Real_Time (QueryPerformanceCounter) around the drawing
--      calls only.
--    - "on screen": additionally waits for DwmFlush, i.e. until the desktop
--      compositor has presented the frame.  This adds up to one display
--      refresh interval (about 16.7 ms at 60 Hz) per phase.

with Ada.Command_Line;
with Ada.Text_IO;            use Ada.Text_IO;
with Ada.Float_Text_IO;
with Ada.Real_Time;          use Ada.Real_Time;
with Ada.Strings.Unbounded;  use Ada.Strings.Unbounded;
with Ada.Unchecked_Conversion;
with Interfaces.C;
with System;
with M_GraphiX;              use M_GraphiX;

procedure Bench_Main is

   use type System.Address;

   Width  : constant := 512;
   Height : constant := 512;
   Red    : constant := 255;
   Green  : constant := 0;
   Blue   : constant := 255;
   Pixels : constant := Width * Height;

   function Initial_Iterations return Positive is
   begin
      if Ada.Command_Line.Argument_Count >= 1 then
         return Positive'Max (1, Positive'Value (Ada.Command_Line.Argument (1)));
      end if;
      return 3;
   exception
      when others =>
         return 3;
   end Initial_Iterations;

   Iterations : constant Positive := Initial_Iterations;

   --  Presentation sync with the desktop compositor (Windows 11 always has
   --  DWM active).  Without this the final BitBlt can return before the
   --  frame actually reaches the screen.
   --
   --  dwmapi is loaded dynamically so the benchmark does not need the
   --  dwmapi import library to be present in the GNAT toolchain.
   type Flush_Function is access function return Interfaces.C.long;
   pragma Convention (Stdcall, Flush_Function);

   function LoadLibraryA (Name : Interfaces.C.char_array) return System.Address;
   pragma Import (Stdcall, LoadLibraryA, "LoadLibraryA");

   function GetProcAddress (Module : System.Address;
                            Name   : Interfaces.C.char_array) return System.Address;
   pragma Import (Stdcall, GetProcAddress, "GetProcAddress");

   function To_Flush_Function is
     new Ada.Unchecked_Conversion (System.Address, Flush_Function);

   Flush_Screen : Flush_Function := null;

   --  Wait until the compositor has presented the latest blit.  Silently
   --  does nothing when DWM is not available.
   procedure Sync_Display is
      Result : Interfaces.C.long;
   begin
      if Flush_Screen /= null then
         Result := Flush_Screen.all;
      end if;
   end Sync_Display;

   function Elapsed (T0, T1 : Time) return Duration is
     (To_Duration (T1 - T0));

   procedure Put_Ms (Label : String; D : Duration) is
      Ms : constant Float := Float (D) * 1000.0;
   begin
      Put (Label);
      Ada.Float_Text_IO.Put (Ms, Fore => 1, Aft => 2, Exp => 0);
      Put_Line (" ms");
   end Put_Ms;

   --  Fill the whole window with the target color using the convenience
   --  routine (one flush per pixel).
   procedure Fill_Convenience is
   begin
      for Y in 0 .. Height - 1 loop
         for X in 0 .. Width - 1 loop
            Set_Pixel_With_Buffer (X, Y, Red, Green, Blue);
         end loop;
      end loop;
   end Fill_Convenience;

   --  Fill the whole window using the low-level primitives with a single
   --  color change and a single flush at the end.
   procedure Fill_Low_Level is
   begin
      GfxLib_SetColor (Red, Green, Blue);
      for Y in 0 .. Height - 1 loop
         for X in 0 .. Width - 1 loop
            GfxLib_SetPixel (X, Y);
         end loop;
      end loop;
      GfxLib_FlushWindow;
   end Fill_Low_Level;

   --  Fill the whole window through the back-buffer clear path.
   procedure Fill_Clear is
   begin
      GfxLib_SetClearWindow_Color (Red, Green, Blue);
      GfxLib_ClearWindow;
      GfxLib_FlushWindow;
   end Fill_Clear;

   --  Fill row by row, flushing every Rows_Per_Flush rows.  When
   --  Set_Color_Per_Pixel is true the foreground color is re-set for every
   --  pixel, like a ray tracer that produces a different color per pixel.
   procedure Fill_Rows (Rows_Per_Flush : Positive;
                        Set_Color_Per_Pixel : Boolean) is
   begin
      if not Set_Color_Per_Pixel then
         GfxLib_SetColor (Red, Green, Blue);
      end if;

      for Y in 0 .. Height - 1 loop
         for X in 0 .. Width - 1 loop
            if Set_Color_Per_Pixel then
               GfxLib_SetColor (Red, Green, Blue);
            end if;
            GfxLib_SetPixel (X, Y);
         end loop;

         if Y mod Rows_Per_Flush = Rows_Per_Flush - 1
           or else Y = Height - 1
         then
            GfxLib_FlushWindow;
         end if;
      end loop;
   end Fill_Rows;

   --  Paint the window black without timing, so each measured fill starts
   --  from the same state.
   procedure Reset_Screen is
   begin
      GfxLib_SetClearWindow_Color (0, 0, 0);
      GfxLib_ClearWindow;
      GfxLib_FlushWindow;
      Sync_Display;
   end Reset_Screen;

   type Sample_Array is array (Positive range <>) of Duration;

   Open_Core     : Sample_Array (1 .. Iterations);
   Open_Present  : Sample_Array (1 .. Iterations);
   Clear_Core    : Sample_Array (1 .. Iterations);
   Clear_Present : Sample_Array (1 .. Iterations);
   Low_Core      : Sample_Array (1 .. Iterations);
   Low_Present   : Sample_Array (1 .. Iterations);
   Conv_Core     : Sample_Array (1 .. Iterations);
   Conv_Present  : Sample_Array (1 .. Iterations);
   Row1_Core     : Sample_Array (1 .. Iterations);
   Row8_Core     : Sample_Array (1 .. Iterations);
   Row16_Core    : Sample_Array (1 .. Iterations);
   RowColor_Core : Sample_Array (1 .. Iterations);
   Close_Core    : Sample_Array (1 .. Iterations);
   Close_Present : Sample_Array (1 .. Iterations);

   function Median (S : Sample_Array) return Duration is
      Copy : Sample_Array (S'Range) := S;
      Tmp  : Duration;
   begin
      for I in Copy'First .. Copy'Last - 1 loop
         for J in I + 1 .. Copy'Last loop
            if Copy (J) < Copy (I) then
               Tmp      := Copy (I);
               Copy (I) := Copy (J);
               Copy (J) := Tmp;
            end if;
         end loop;
      end loop;
      return Copy (Copy'First + (Copy'Length - 1) / 2);
   end Median;

   function Minimum (S : Sample_Array) return Duration is
      M : Duration := S (S'First);
   begin
      for I in S'Range loop
         if S (I) < M then
            M := S (I);
         end if;
      end loop;
      return M;
   end Minimum;

   function Maximum (S : Sample_Array) return Duration is
      M : Duration := S (S'First);
   begin
      for I in S'Range loop
         if S (I) > M then
            M := S (I);
         end if;
      end loop;
      return M;
   end Maximum;

   procedure Put_Summary (Label : String; S : Sample_Array) is
   begin
      Put (Label);
      Ada.Float_Text_IO.Put (Float (Minimum (S)) * 1000.0, Fore => 1, Aft => 2, Exp => 0);
      Put (" / ");
      Ada.Float_Text_IO.Put (Float (Median (S)) * 1000.0, Fore => 1, Aft => 2, Exp => 0);
      Put (" / ");
      Ada.Float_Text_IO.Put (Float (Maximum (S)) * 1000.0, Fore => 1, Aft => 2, Exp => 0);
      Put_Line (" ms   (min / median / max)");
   end Put_Summary;

   T0, T1 : Time;

begin
   declare
      Module : constant System.Address :=
        LoadLibraryA (Interfaces.C.To_C ("dwmapi.dll"));
      Proc   : System.Address;
   begin
      if Module /= System.Null_Address then
         Proc := GetProcAddress (Module, Interfaces.C.To_C ("DwmFlush"));
         if Proc /= System.Null_Address then
            Flush_Screen := To_Flush_Function (Proc);
         end if;
      end if;
   end;

   Put_Line ("M_GraphiX benchmark");
   Put_Line ("  window            : 512 x 512 client area");
   Put_Line ("  pixels per fill   :" & Integer'Image (Pixels));
   Put_Line ("  iterations        :" & Integer'Image (Iterations));
   Put_Line ("  presentation sync : " &
             (if Flush_Screen /= null then "DwmFlush (enabled)" else "not available"));
   New_Line;

   --  Warm-up: registers the window class, initialises GDI and the DIB
   --  machinery, then closes the window again.  Not part of the samples.
   Put_Line ("Warming up ...");
   T0 := Clock;
   Open_Image_Window (Width, Height, True, To_Unbounded_String ("M_GraphiX benchmark (warm-up)"));
   T1 := Clock;
   Put_Ms ("  first (cold) open :", Elapsed (T0, T1));
   Sync_Display;
   T1 := Clock;
   Put_Ms ("  ... fully shown   :", Elapsed (T0, T1));
   GfxLib_CloseWindow;
   New_Line;

   for I in 1 .. Iterations loop
      Put_Line ("Iteration" & Integer'Image (I));

      --  Open ---------------------------------------------------------
      T0 := Clock;
      Open_Image_Window (Width, Height, True,
                         To_Unbounded_String ("M_GraphiX benchmark" & Integer'Image (I)));
      T1 := Clock;
      Open_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  open (API)                     :", Open_Core (I));

      Sync_Display;
      T1 := Clock;
      Open_Present (I) := Elapsed (T0, T1);
      Put_Ms ("  open (on screen)               :", Open_Present (I));

      --  Fill through ClearWindow ------------------------------------
      Reset_Screen;
      T0 := Clock;
      Fill_Clear;
      T1 := Clock;
      Clear_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  fill via ClearWindow (API)     :", Clear_Core (I));
      Sync_Display;
      T1 := Clock;
      Clear_Present (I) := Elapsed (T0, T1);
      Put_Ms ("  fill via ClearWindow (on screen):", Clear_Present (I));

      --  Fill through low-level pixel calls --------------------------
      Reset_Screen;
      T0 := Clock;
      Fill_Low_Level;
      T1 := Clock;
      Low_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  fill via GfxLib_SetPixel (API) :", Low_Core (I));
      Sync_Display;
      T1 := Clock;
      Low_Present (I) := Elapsed (T0, T1);
      Put_Ms ("  fill via GfxLib_SetPixel (shown):", Low_Present (I));

      --  Fill through the convenience routine ------------------------
      Reset_Screen;
      T0 := Clock;
      Fill_Convenience;
      T1 := Clock;
      Conv_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  fill via Set_Pixel_With_Buffer :", Conv_Core (I));
      Sync_Display;
      T1 := Clock;
      Conv_Present (I) := Elapsed (T0, T1);
      Put_Ms ("  fill ... (on screen)           :", Conv_Present (I));

      --  Progressive fill variants: one color change, flush per N rows ---
      Reset_Screen;
      T0 := Clock;
      Fill_Rows (1, False);
      T1 := Clock;
      Row1_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  flush every row                :", Row1_Core (I));

      Reset_Screen;
      T0 := Clock;
      Fill_Rows (8, False);
      T1 := Clock;
      Row8_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  flush every 8 rows             :", Row8_Core (I));

      Reset_Screen;
      T0 := Clock;
      Fill_Rows (16, False);
      T1 := Clock;
      Row16_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  flush every 16 rows            :", Row16_Core (I));

      Reset_Screen;
      T0 := Clock;
      Fill_Rows (1, True);
      T1 := Clock;
      RowColor_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  color per pixel + flush per row:", RowColor_Core (I));

      --  Close --------------------------------------------------------
      T0 := Clock;
      GfxLib_CloseWindow;
      T1 := Clock;
      Close_Core (I) := Elapsed (T0, T1);
      Put_Ms ("  close (API)                    :", Close_Core (I));
      Sync_Display;
      T1 := Clock;
      Close_Present (I) := Elapsed (T0, T1);
      Put_Ms ("  close (on screen)              :", Close_Present (I));
      New_Line;
   end loop;

   Put_Line ("Summary (min / median / max)");
   Put_Summary ("  open (API)                      :", Open_Core);
   Put_Summary ("  open (on screen)                :", Open_Present);
   Put_Summary ("  fill via ClearWindow (API)      :", Clear_Core);
   Put_Summary ("  fill via ClearWindow (on screen):", Clear_Present);
   Put_Summary ("  fill via GfxLib_SetPixel (API)  :", Low_Core);
   Put_Summary ("  fill via GfxLib_SetPixel (shown):", Low_Present);
   Put_Summary ("  fill via Set_Pixel_With_Buffer  :", Conv_Core);
   Put_Summary ("  fill ... (on screen)            :", Conv_Present);
   Put_Summary ("  flush every row                 :", Row1_Core);
   Put_Summary ("  flush every 8 rows              :", Row8_Core);
   Put_Summary ("  flush every 16 rows             :", Row16_Core);
   Put_Summary ("  color per pixel + flush per row :", RowColor_Core);
   Put_Summary ("  close (API)                     :", Close_Core);
   Put_Summary ("  close (on screen)               :", Close_Present);
   New_Line;

   Put_Line ("Full cycle, open + fill + close");
   declare
      Clear_Total : Sample_Array (1 .. Iterations);
      Low_Total   : Sample_Array (1 .. Iterations);
      Conv_Total  : Sample_Array (1 .. Iterations);
      Clear_Shown : Sample_Array (1 .. Iterations);
      Low_Shown   : Sample_Array (1 .. Iterations);
      Conv_Shown  : Sample_Array (1 .. Iterations);
      Row1_Total  : Sample_Array (1 .. Iterations);
      Row8_Total  : Sample_Array (1 .. Iterations);
   begin
      for I in 1 .. Iterations loop
         Clear_Total (I) := Open_Core (I) + Clear_Core (I) + Close_Core (I);
         Low_Total (I)   := Open_Core (I) + Low_Core (I) + Close_Core (I);
         Conv_Total (I)  := Open_Core (I) + Conv_Core (I) + Close_Core (I);
         Clear_Shown (I) := Open_Present (I) + Clear_Present (I) + Close_Present (I);
         Low_Shown (I)   := Open_Present (I) + Low_Present (I) + Close_Present (I);
         Conv_Shown (I)  := Open_Present (I) + Conv_Present (I) + Close_Present (I);
         Row1_Total (I)  := Open_Core (I) + Row1_Core (I) + Close_Core (I);
         Row8_Total (I)  := Open_Core (I) + Row8_Core (I) + Close_Core (I);
      end loop;
      Put_Summary ("  ClearWindow, API only           :", Clear_Total);
      Put_Summary ("  ClearWindow, on screen          :", Clear_Shown);
      Put_Summary ("  GfxLib_SetPixel, API only       :", Low_Total);
      Put_Summary ("  GfxLib_SetPixel, on screen      :", Low_Shown);
      Put_Summary ("  flush every row, API only       :", Row1_Total);
      Put_Summary ("  flush every 8 rows, API only    :", Row8_Total);
      Put_Summary ("  Set_Pixel_With_Buffer, API only :", Conv_Total);
      Put_Summary ("  Set_Pixel_With_Buffer, shown    :", Conv_Shown);
   end;

   --  Cost breakdown of the convenience routine: how much of its ~5 s is
   --  spent in the color change, in the pixel plot + flush, and in the
   --  Ada-side frame buffer update?
   Put_Line ("Cost breakdown (one open window, 262144 calls per row)");
   Open_Image_Window (Width, Height, True, To_Unbounded_String ("M_GraphiX breakdown"));

   T0 := Clock;
   for I in 1 .. Pixels loop
      GfxLib_SetColor (Red, Green, Blue);
   end loop;
   T1 := Clock;
   Put_Ms ("  GfxLib_SetColor only            :", Elapsed (T0, T1));

   T0 := Clock;
   GfxLib_SetColor (Red, Green, Blue);
   for I in 1 .. Pixels loop
      GfxLib_SetPixel ((I - 1) mod Width, (I - 1) / Width);
      GfxLib_FlushWindow;
   end loop;
   T1 := Clock;
   Put_Ms ("  GfxLib_SetPixel + FlushWindow   :", Elapsed (T0, T1));

   GfxLib_CloseWindow;
   New_Line;

   --  One complete, user-visible lifecycle: open, fill, wait for the frame
   --  to be presented, close, wait for the window to disappear.
   Put_Line ("Minimal end-to-end cycle (open, fill, present, close, gone)");
   declare
      Min_Low  : Sample_Array (1 .. Iterations);
      Min_Row8 : Sample_Array (1 .. Iterations);
      Min_Conv : Sample_Array (1 .. Iterations);
   begin
      for I in 1 .. Iterations loop
         T0 := Clock;
         Open_Image_Window (Width, Height, True,
                            To_Unbounded_String ("M_GraphiX minimal" & Integer'Image (I)));
         Fill_Low_Level;
         Sync_Display;
         GfxLib_CloseWindow;
         Sync_Display;
         T1 := Clock;
         Min_Low (I) := Elapsed (T0, T1);

         T0 := Clock;
         Open_Image_Window (Width, Height, True,
                            To_Unbounded_String ("M_GraphiX minimal" & Integer'Image (I)));
         Fill_Rows (8, False);
         Sync_Display;
         GfxLib_CloseWindow;
         Sync_Display;
         T1 := Clock;
         Min_Row8 (I) := Elapsed (T0, T1);

         T0 := Clock;
         Open_Image_Window (Width, Height, True,
                            To_Unbounded_String ("M_GraphiX minimal" & Integer'Image (I)));
         Fill_Convenience;
         Sync_Display;
         GfxLib_CloseWindow;
         Sync_Display;
         T1 := Clock;
         Min_Conv (I) := Elapsed (T0, T1);
      end loop;
      Put_Summary ("  GfxLib_SetPixel path  :", Min_Low);
      Put_Summary ("  flush every 8 rows    :", Min_Row8);
      Put_Summary ("  Set_Pixel_With_Buffer :", Min_Conv);
   end;

end Bench_Main;
