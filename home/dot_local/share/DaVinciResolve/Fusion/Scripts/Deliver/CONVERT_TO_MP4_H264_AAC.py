"""For DaVinci Resolve, after a render: writes the markers of the timeline to a file, and makes an .mp4
with H.264 and AAC beside the video. Nothing that is there already is written over."""
import os
import subprocess
import sys
import tempfile


def video_bitrate(path):
    """The bit rate of the video in kbit/s, or None when ffprobe cannot say it."""
    command = ['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=bit_rate',
               '-of', 'default=noprint_wrappers=1:nokey=1', path]
    try:
        # Some files have more than one line of it, all the same
        return int(subprocess.check_output(command, text=True).split()[0]) // 1000 or None
    except (OSError, subprocess.CalledProcessError, ValueError, IndexError):
        return None


def output_for(source):
    """The name of the .mp4, which is never that of the source."""
    base, ending = os.path.splitext(source)
    return base + ('_h264.mp4' if ending.lower() == '.mp4' else '.mp4')


def put_in_place(made, output):
    """Gives the finished file its name, and fails when another file has got that in the meantime."""
    try:
        os.link(made, output)
        os.unlink(made)
    except FileExistsError:
        raise
    except OSError:
        # A disk without links, such as exFAT
        if os.path.lexists(output):
            raise FileExistsError(output) from None
        os.rename(made, output)


def convert(source):
    """Makes the .mp4. Returns whether it worked."""
    output = output_for(source)
    if not os.path.isfile(source):
        print(f"There is no rendered file {source}.", file=sys.stderr)
        return False
    if os.path.lexists(output):
        print(f"{output} is there already, so nothing was converted. Move it or give it another name.", file=sys.stderr)
        return False
    rate = f"{video_bitrate(source) or 30000}k"
    print(f"Video bit rate: {rate}")
    made = None
    try:
        # Under another name until it is whole
        handle, made = tempfile.mkstemp(prefix='.converting-', suffix='.mp4', dir=os.path.dirname(output) or '.')
        os.close(handle)
        # Players expect 4:2:0, and H.264 High can hold no more, such as the 4:2:2 of DNxHR HQ
        subprocess.run(['ffmpeg', '-nostdin', '-v', 'warning', '-y', '-i', source, '-c:v', 'libx264',
                        '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-b:v', rate, '-maxrate', rate,
                        '-bufsize', rate, '-c:a', 'aac', '-b:a', '320k',
                        '-movflags', '+faststart', made], check=True)
        # mkstemp lets only the owner read it, and the source says who may
        os.chmod(made, os.stat(source).st_mode & 0o666)
        put_in_place(made, output)
        made = None
    except FileExistsError:
        print(f"{output} came in the meantime, so it was left as it is.", file=sys.stderr)
        return False
    except (OSError, subprocess.CalledProcessError) as error:
        print(f"The conversion failed: {error}", file=sys.stderr)
        return False
    finally:
        if made and os.path.exists(made):
            os.unlink(made)
    print(f"Converted to {output}")
    return True


def export_markers(job_id):
    """Runs the script beside this one. Returns whether it worked."""
    script = os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])), 'EXPORT_MARKERS_TO_CSV_YT_STAMPS.py')
    try:
        done = subprocess.run([sys.executable or 'python3', script, 'job_id', job_id], capture_output=True, text=True)
    except OSError as error:
        print(f"The markers were not exported: {error}", file=sys.stderr)
        return False
    print(done.stdout, end='')
    if done.returncode != 0:
        print(f"The markers were not exported: {done.stderr}", file=sys.stderr)
    return done.returncode == 0


def main():
    # Resolve gives these to a script that it starts for a job: job, status, error, and resolve
    if status != 'RenderCompleted':
        print(f"The render did not complete. {error or ''}", file=sys.stderr)
        return 1
    project = resolve.GetProjectManager().GetCurrentProject()
    rendered = next((one for one in project.GetRenderJobList() if one['JobId'] == job), None)
    if rendered is None:
        print(f"The render job {job} is not in the project.", file=sys.stderr)
        return 1
    # The video is still converted when the markers fail, and then the script fails at its end
    markers = export_markers(job)
    converted = convert(os.path.join(rendered['TargetDir'], rendered['OutputFilename']))
    return 0 if markers and converted else 1


if __name__ == '__main__':
    sys.exit(main())
