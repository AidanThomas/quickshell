.pragma library

function desktopEntryFor(notification, desktopEntries) {
  if (!notification)
    return null;

  if (notification.desktopEntry !== "") {
    for (const entry of desktopEntries) {
      if (entry.id === notification.desktopEntry)
        return entry;
    }
  }

  for (const entry of desktopEntries) {
    if (entry.name.toLowerCase() === notification.appName.toLowerCase())
      return entry;
  }

  return null;
}

function iconFor(notification, desktopEntries) {
  if (!notification)
    return ""

  if (notification.appIcon !== "")
    return notification.appIcon

  const entry = desktopEntryFor(notification, desktopEntries)

  return entry ? entry.icon : ""
}

function historySections(notifications, metadata, unreadOnly) {
  const sections = { critical: [], unread: [], earlier: [] };
  const newestFirst = Array.from(notifications).reverse();
  for (const notification of newestFirst) {
    if (!notification)
      continue;
    const unread = !(metadata[notification.id]?.read ?? false);
    if (unreadOnly && !unread)
      continue;

    if (notification.urgency === 2)
      sections.critical.push(notification);
    else if (unread)
      sections.unread.push(notification);
    else
      sections.earlier.push(notification);
  }
  return sections;
}

function historyRows(sections, earlierExpanded) {
  const rows = [];
  for (const notification of sections.critical)
    rows.push({ kind: "critical", notification, first: true, last: true });

  if (sections.unread.length > 0) {
    rows.push({ kind: "unreadHeader", count: sections.unread.length });
    for (let i = 0; i < sections.unread.length; i++)
      rows.push({ kind: "notification", notification: sections.unread[i],
        first: i === 0, last: i === sections.unread.length - 1 });
  }

  if (sections.earlier.length > 0) {
    rows.push({ kind: "earlierHeader", count: sections.earlier.length });
    if (earlierExpanded) {
      for (let i = 0; i < sections.earlier.length; i++)
        rows.push({ kind: "notification", notification: sections.earlier[i],
          first: i === 0, last: i === sections.earlier.length - 1 });
    }
  }
  return rows;
}
