# 2. Install the KDE desktop

The Plasma desktop with sound, a sign-in screen, and the programs for every day. It needs [the base install](01-base-install.md).

There is a video of an older version of this page: [KDE on Arch](https://www.youtube.com/watch?v=YxQuUV_Ishc).

1. Install sound. It starts by itself, and has to come before Plasma, which would bring `jack2` in its place:

   ```sh
   sudo pacman -S --needed pipewire pipewire-alsa pipewire-jack pipewire-pulse wireplumber gst-plugin-pipewire
   ```

2. Install letters for Chinese, Japanese, and Korean, and common Western ones:

   ```sh
   sudo pacman -S --needed adobe-source-han-sans-otc-fonts adobe-source-han-serif-otc-fonts noto-fonts noto-fonts-emoji ttf-liberation
   ```

3. Install Plasma with its sign-in screen, a file manager, an editor, and viewers. Press Enter where pacman asks which of two packages to take:

   ```sh
   sudo pacman -S --needed plasma-meta tesseract-data-eng konsole dolphin kate ark gwenview okular
   ```

4. Let the sign-in screen come up at each start:

   ```sh
   sudo systemctl enable plasmalogin
   ```

Do not restart yet. Next: [the graphics driver](03-hardware-drivers.md).
