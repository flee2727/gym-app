# Screen Flows

## Member
Home → membership status / QR entry / occupancy
Workout → assigned individual PT plan and workout logs
Nutrition → individual dietitian plan, meal records and water
Calendar → group classes and PT appointments
Profile → contract, consent, sport history and account settings

## Staff
PT / dietitian dashboard → assigned members → permitted progress records
PT → create an individual multi-day plan for one assigned member → member workout screen
Dietitian → create an individual nutrition plan for one assigned member → member nutrition screen
PT → appointment requests → confirm / reject / complete

## Owner
Owner dashboard → member overview and live aggregate occupancy
Operations → membership packages and assignments, member tracking, staff-to-member assignments, gym capacity/freeze settings
Operations → freeze request approvals, complaints, group classes and announcements

## Reception
Reception dashboard → search member by name/phone → inspect membership validity and current check-in
Valid membership → server-validated check-in
Open check-in → server-validated checkout

## Access boundaries
- Reception sees only directory fields, membership status and check-in records; no health forms or private messages.
- Check-in/checkout is performed through server-side RPCs; membership validity is rechecked on the server.
- Owner occupancy is an aggregate only; no other member's check-in history is exposed through the occupancy function.
- PT and dietitian access remains limited to active member assignments.
