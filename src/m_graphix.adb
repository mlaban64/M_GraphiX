with Ada.Text_IO;         use Ada.Text_IO;
with Ada.Integer_Text_IO; use Ada.Integer_Text_IO;

package body M_GraphiX is

   procedure Set_Pixel_With_Buffer_No_Flush (x, y, r, g, b : in Integer) is
   begin
      --  Set the pixel on the screen window, but do not present it yet
      GfxLib_SetColor (r, g, b);
      GfxLib_SetPixel (x, y);
      --  Set the pixel in the image buffer
      Gfx_Main_Image.ImageBuffer (x, y).r := Gfx_Byte (r);
      Gfx_Main_Image.ImageBuffer (x, y).g := Gfx_Byte (g);
      Gfx_Main_Image.ImageBuffer (x, y).b := Gfx_Byte (b);
   end Set_Pixel_With_Buffer_No_Flush;

   procedure Set_Pixel_With_Buffer (x, y, r, g, b : in Integer) is
   begin
      Set_Pixel_With_Buffer_No_Flush (x, y, r, g, b);
      GfxLib_FlushWindow;
   end Set_Pixel_With_Buffer;

   procedure Set_Pixel_With_Buffer_Radiance_No_Flush (x, y : in Integer; r, g, b : in Float) is
      Ri, Gi, Bi : Integer;
   begin
      --  Compute R and clip in 0..255 range
      Ri := Integer (Float'Floor (0.5 + r * 255.0));
      if Ri < 0 then
         Ri := 0;
      elsif Ri > 255 then
         Ri := 255;
      end if;

      --  Compute G and clip in 0..255 range
      Gi := Integer (Float'Floor (0.5 + g * 255.0));
      if Gi < 0 then
         Gi := 0;
      elsif Gi > 255 then
         Gi := 255;
      end if;

      --  Compute B and clip in 0..255 range
      Bi := Integer (Float'Floor (0.5 + b * 255.0));
      if Bi < 0 then
         Bi := 0;
      elsif Bi > 255 then
         Bi := 255;
      end if;

      Set_Pixel_With_Buffer_No_Flush (x, y, Ri, Gi, Bi);
   end Set_Pixel_With_Buffer_Radiance_No_Flush;

   procedure Set_Pixel_With_Buffer_Radiance (x, y : in Integer; r, g, b : in Float) is
   begin
      Set_Pixel_With_Buffer_Radiance_No_Flush (x, y, r, g, b);
      GfxLib_FlushWindow;
   end Set_Pixel_With_Buffer_Radiance;

   procedure Set_Pixel_No_Flush (x, y, r, g, b : in Integer) is
   begin
      --  Set the pixel on the screen window, but do not present it yet
      GfxLib_SetColor (r, g, b);
      GfxLib_SetPixel (x, y);
   end Set_Pixel_No_Flush;

   procedure Set_Pixel (x, y, r, g, b : in Integer) is
   begin
      Set_Pixel_No_Flush (x, y, r, g, b);
      GfxLib_FlushWindow;
   end Set_Pixel;

   procedure Open_Image_Window (XRes, YRes : in Integer; Create_Buffer : in Boolean; Win_Title : in Unbounded_String) is
   begin
      GfxLib_OpenWindow (XRes, YRes, To_String (Win_Title));
      -- GfxLib_OpenWindow (XRes, YRes, " " & To_String (Win_Title) & " ");
      --  Surrounding the window title with a space, as it seems not to terminate properly without it...

      if Create_Buffer = True then
         Gfx_Main_Image      := new Gfx_Image (XRes - 1, YRes - 1);
         Gfx_Main_Image.XRes := XRes;
         Gfx_Main_Image.YRes := YRes;
      end if;

   end Open_Image_Window;

   procedure Save_Image (File_Path : in Unbounded_String) is
      GfxFile : File_Type;
   begin
      Create (GfxFile, Out_File, To_String (File_Path));
      Set_Output (GfxFile);

      Put_Line ("P3");
      Put (Gfx_Main_Image.XRes);
      New_Line;
      Put (Gfx_Main_Image.YRes);
      New_Line;
      Put_Line ("255");

      for y in 0 .. Gfx_Main_Image.YRes - 1 loop
         for x in 0 .. Gfx_Main_Image.XRes - 1 loop
            Put (Integer (Gfx_Main_Image.ImageBuffer (x, y).r), 4);
            Put (Integer (Gfx_Main_Image.ImageBuffer (x, y).g), 4);
            Put (Integer (Gfx_Main_Image.ImageBuffer (x, y).b), 4);
            New_Line;
         end loop;
         New_Line;
      end loop;

      Set_Output (Standard_Output);
      Close (GfxFile);
   end Save_Image;

end M_GraphiX;
