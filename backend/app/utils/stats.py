def attendance_metrics(present: int, absent: int, late: int) -> tuple[int, float, float]:
    total = present + absent + late
    if total == 0:
        return 0, 0.0, 0.0
    attendance_rate = round((present + late) / total * 100, 2)
    absence_rate = round(absent / total * 100, 2)
    return total, attendance_rate, absence_rate
