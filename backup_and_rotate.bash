#!/bin/bash

# --- CONFIGURATION ---
SOURCE_DIR="/home/wes/mc-server/worlds"        # Folder to back up
BACKUP_ROOT="/home/wes/gdrive_mount/wes_minecraft_backups"      # Where backups are stored
DATE=$(date +%Y-%m-%d)
BACKUP_PATH="$BACKUP_ROOT/${DATE}_backup"
ZIP_NAME="${DATE}_archive.zip"

# Create the timestamped directory
mkdir -p "$BACKUP_PATH"

# --- EXECUTION ---
# Zip the source folder recursively
zip -r "$BACKUP_PATH/$ZIP_NAME" "$SOURCE_DIR"

echo "Backup created at $BACKUP_PATH/$ZIP_NAME"

# --- RETENTION LOGIC (GFS - Grandfather Father Son) ---
# Apply retention policy based on backup age:
# - Days 0-7: Keep all (daily)
# - Days 8-30: Keep only Sundays (weekly)
# - Days 31-365: Keep only 1st of month (monthly)
# - Days 365+: Keep only January 1st (yearly)

find "$BACKUP_ROOT" -type d -name "*_backup" | while read backup_dir; do
    # Extract date from directory name (format: YYYY-MM-DD_backup)
    backup_date=$(basename "$backup_dir" | cut -d'_' -f1)
    
    # Calculate age in days
    backup_unix=$(date -d "$backup_date" +%s 2>/dev/null) || continue
    today_unix=$(date -d "$DATE" +%s)
    age_days=$(( (today_unix - backup_unix) / 86400 ))
    
    should_delete=0
    day_of_week=$(date -d "$backup_date" +%A)
    day_of_month=$(date -d "$backup_date" +%d)
    month_day=$(date -d "$backup_date" +%m-%d)
    
    if [ $age_days -le 7 ]; then
        # Keep all daily backups for the first 7 days
        should_delete=0
    elif [ $age_days -le 30 ]; then
        # For days 8-30, keep Sundays OR monthly/yearly backups
        if [ "$day_of_week" = "Sunday" ] || [ "$day_of_month" = "01" ] || [ "$month_day" = "01-01" ]; then
            should_delete=0
        else
            should_delete=1
        fi
    elif [ $age_days -le 365 ]; then
        # For days 31-365, keep 1st of month OR yearly backups
        if [ "$day_of_month" = "01" ] || [ "$month_day" = "01-01" ]; then
            should_delete=0
        else
            should_delete=1
        fi
    else
        # For older than 365 days, keep only January 1st (yearly)
        if [ "$month_day" = "01-01" ]; then
            should_delete=0
        else
            should_delete=1
        fi
    fi
    
    if [ $should_delete -eq 1 ]; then
        echo "Deleting: $(basename "$backup_dir")"
        rm -rf "$backup_dir"
    fi
done

echo "Retention policy applied."