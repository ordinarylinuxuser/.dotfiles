"""For DaVinci Resolve, after a render: writes the blue markers of the timeline to a file beside the video,
each with its time, as YouTube wants them. A file that is there already is not written over."""
import csv
import io
import os
import sys


def time_of(frame, rate):
    """Minutes and seconds, with hours only when there are some."""
    seconds = int(frame / rate)
    hours, minutes, seconds = seconds // 3600, seconds // 60 % 60, seconds % 60
    return (f"{hours}:" if hours else '') + f"{minutes:02d}:{seconds:02d}"


def connect():
    """Resolve itself, also for a script that it did not start."""
    try:
        import DaVinciResolveScript
    except ImportError:
        sys.path.append('/opt/resolve/Developer/Scripting/Modules')
        import DaVinciResolveScript
    return DaVinciResolveScript.scriptapp('Resolve')


def main():
    # From the script beside this one, or as a script of the job itself
    job_id = sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == 'job_id' else globals().get('job')
    app = connect()
    if app is None:
        print("Resolve does not answer.", file=sys.stderr)
        return 1
    project = app.GetProjectManager().GetCurrentProject()
    rendered = next((one for one in project.GetRenderJobList() if one['JobId'] == job_id), None)
    if rendered is None:
        print(f"The render job {job_id} is not in the project.", file=sys.stderr)
        return 1
    markers = project.GetCurrentTimeline().GetMarkers()
    rate = float(project.GetSetting('timelineFrameRate'))
    blue = [frame for frame in sorted(markers) if markers[frame]['color'] == 'Blue']

    text = io.StringIO()
    rows = csv.writer(text)
    rows.writerow(['Timecode', 'Marker Name'])
    rows.writerows([time_of(frame, rate), markers[frame]['name']] for frame in blue)
    path = os.path.join(rendered['TargetDir'], f"{project.GetName().replace(' ', '_')}_TIMESTMAPS.csv")
    try:
        with open(path, 'x', newline='', encoding='utf-8') as file:
            file.write(text.getvalue())
    except FileExistsError:
        print(f"{path} is there already, so nothing was exported. Move it or give it another name.", file=sys.stderr)
        return 1
    left_out = len(markers) - len(blue)
    print(f"Exported {len(blue)} blue markers to {path}" + (f", and left out {left_out} of other colours" if left_out else ''))
    return 0


if __name__ == '__main__':
    sys.exit(main())
