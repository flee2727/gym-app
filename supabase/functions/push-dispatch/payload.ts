// Only generic content appears in operating-system notifications.
// The authenticated app fetches the actual notification after opening.
export function notificationPayload(token: string, notificationId: string, now = Date.now()) {
  return {
    message: {
      token,
      notification: { title: "H2HFITNESS", body: "Yeni bildirimin var." },
      android: {
        priority: "high",
        ttl: "300s",
        notification: { visibility: "PRIVATE", tag: notificationId },
      },
      apns: {
        headers: {
          "apns-push-type": "alert",
          "apns-priority": "10",
          "apns-expiration": String(Math.floor(now / 1000) + 300),
        },
        payload: { aps: { sound: "default" } },
      },
    },
  };
}
