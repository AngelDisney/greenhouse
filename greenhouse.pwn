#define void%0(%1) forward %0(%1); public%0(%1)

#define MAX_GREENHOUSES        (2000)
#define GREENHOUSE_MAX_PER_PLAYER (5)

#define GREENHOUSE_GROW_TIME   (600)  
#define GREENHOUSE_STEP_COUNT  (5)

enum e_greenhouse
{
    GH_ID,
    GH_OWNER,

    Float:GH_X,
    Float:GH_Y,
    Float:GH_Z,

    GH_STEP,
    GH_LEVEL,

    GH_TIME_END, 

    GH_OBJECT,
    Text3D:GH_TEXT,

    bool:GH_ACTIVE
}

new greenhouse[MAX_GREENHOUSES][e_greenhouse];
new GreenhouseTimer; 

new greenhouse_active[MAX_GREENHOUSES];
new greenhouse_active_count;

stock Greenhouse_Init()
{
    GreenhouseTimer = SetTimer("Greenhouse_Timer", 1000, true);
    return 1;
}

void Greenhouse_Timer() 
{
    new now = gettime();

    for(new x; x < greenhouse_active_count; x++)
    {
        new i = greenhouse_active[x];

        if(!greenhouse[i][GH_ACTIVE])
            continue;

        if(greenhouse[i][GH_TIME_END] > now)
            continue;

        if(greenhouse[i][GH_STEP] >= GREENHOUSE_STEP_COUNT)
            continue;

        greenhouse[i][GH_STEP]++;

        Greenhouse_Save(i);
        Greenhouse_UpdateObject(i);
        Greenhouse_UpdateTextFast(i);

        new grow_time = GREENHOUSE_GROW_TIME;

        if(greenhouse[i][GH_LEVEL] > 0)
            grow_time /= 2;

        greenhouse[i][GH_TIME_END] = now + (grow_time / GREENHOUSE_STEP_COUNT);
    }
    return 1;
}

stock Greenhouse_Upgrade(id)
{
    if(greenhouse[id][GH_LEVEL] >= 1)
        return 0;

    greenhouse[id][GH_LEVEL] = 1;

    Greenhouse_Save(id);
    Greenhouse_UpdateTextFast(id);

    return 1;
}

stock Greenhouse_Save(id)
{
    new query[256];

    format(query, sizeof query,
        "UPDATE greenhouses SET step=%d, level=%d, time=%d WHERE id=%d",
        greenhouse[id][GH_STEP],
        greenhouse[id][GH_LEVEL],
        greenhouse[id][GH_TIME_END],
        greenhouse[id][GH_ID]
    );

    mysql_tquery(cannabis_db, query);
    return 1;
}

stock Greenhouse_UpdateObject(id)
{
    new const greenhouse_models[] =
    {
        19473, 
        19474,
        19475,
        19476,
        19477 
    };

    if(!greenhouse[id][GH_OBJECT])
    {
        greenhouse[id][GH_OBJECT] = CreateDynamicObject(
            greenhouse_models[greenhouse[id][GH_STEP]],
            greenhouse[id][GH_X],
            greenhouse[id][GH_Y],
            greenhouse[id][GH_Z],
            0.0,0.0,0.0
        );
        return 1;
    }

    SetDynamicObjectModel(
        greenhouse[id][GH_OBJECT],
        greenhouse_models[greenhouse[id][GH_STEP]]
    );

    return 1;
}
 
stock Greenhouse_UpdateTextFast(id)
{
    new string[64];

    format(string, sizeof string,
        "Теплица\nРост: %d/%d\nУровень: %d",
        greenhouse[id][GH_STEP],
        GREENHOUSE_STEP_COUNT,
        greenhouse[id][GH_LEVEL]
    );

    UpdateDynamic3DTextLabelText(
        greenhouse[id][GH_TEXT],
        0xFFFFFFFF,
        string
    );
}

stock Greenhouse_Load(playerid)
{
    new query[128];
    format(query, sizeof query,
        "SELECT * FROM greenhouses WHERE owner = %d LIMIT %d",
        playerid, GREENHOUSE_MAX_PER_PLAYER
    );

    mysql_tquery(cannabis_db, query, "Greenhouse_OnLoad", "d", playerid);
    return 1;
}
 
void Greenhouse_OnLoad(playerid)
{
    new rows = cache_num_rows();

    for(new i; i < rows; i++)
    {
        new id = i;

        cache_get_value_name_int(i, "id", greenhouse[id][GH_ID]);
        cache_get_value_name_int(i, "owner", greenhouse[id][GH_OWNER]);

        cache_get_value_name_float(i, "x", greenhouse[id][GH_X]);
        cache_get_value_name_float(i, "y", greenhouse[id][GH_Y]);
        cache_get_value_name_float(i, "z", greenhouse[id][GH_Z]);

        cache_get_value_name_int(i, "step", greenhouse[id][GH_STEP]);
        cache_get_value_name_int(i, "level", greenhouse[id][GH_LEVEL]);
        cache_get_value_name_int(i, "time", greenhouse[id][GH_TIME_END]);

        greenhouse[id][GH_ACTIVE] = true;

        Greenhouse_UpdateObject(id);
        Greenhouse_UpdateText(id);
    }

    return 1;
}

stock Greenhouse_Unload(playerid)
{ 
    for(new i; i < greenhouse_active_count; i++)
    {
        if(!greenhouse[i][GH_ACTIVE]) continue;
        if(greenhouse[i][GH_OWNER] != playerid) continue;

        if(greenhouse_active[i] == i)
        {
            greenhouse_active[i] = greenhouse_active[--greenhouse_active_count];
            break;
        }

        Greenhouse_Save(i);

        DestroyDynamicObject(greenhouse[i][GH_OBJECT]);
        DestroyDynamic3DTextLabel(greenhouse[i][GH_TEXT]);

        greenhouse[i][GH_ACTIVE] = false;
    }
    return 1;
}

stock Greenhouse_Create(playerid, Float:x, Float:y, Float:z)
{
    new count = Greenhouse_CountPlayer(playerid);

    if(count >= GREENHOUSE_MAX_PER_PLAYER)
        return SendClientMessage(playerid, -1, "Максимум 5 теплиц!");

    new id = Greenhouse_GetFreeID();
    if(id == -1) return 0;

    greenhouse_active[greenhouse_active_count++] = id;

    greenhouse[id][GH_OWNER] = playerid;
    greenhouse[id][GH_X] = x;
    greenhouse[id][GH_Y] = y;
    greenhouse[id][GH_Z] = z;

    greenhouse[id][GH_STEP] = 0;
    greenhouse[id][GH_LEVEL] = 0;

    greenhouse[id][GH_TIME_END] = gettime() + GREENHOUSE_GROW_TIME;
    greenhouse[id][GH_ACTIVE] = true;

    Greenhouse_UpdateObject(id);
    Greenhouse_UpdateText(id);

    new query[256];
    format(query,sizeof query,
        "INSERT INTO greenhouses (owner,x,y,z,step,level,time) VALUES (%d,%f,%f,%f,0,0,%d)",
        playerid,x,y,z,greenhouse[id][GH_TIME_END]
    );
    mysql_tquery(cannabis_db, query);

    return 1;
}

stock Greenhouse_GetGrowTime(id)
{
    if(greenhouse[id][GH_LEVEL] > 0)
        return GREENHOUSE_GROW_TIME / 2;

    return GREENHOUSE_GROW_TIME;
}

stock Greenhouse_CountPlayer(playerid)
{
    new c;
    for(new i; i < MAX_GREENHOUSES; i++)
        if(greenhouse[i][GH_ACTIVE] && greenhouse[i][GH_OWNER] == playerid)
            c++;
    return c;
}

CMD:greenhouse(playerid)
{
    for(new x; x < greenhouse_active_count; x++)
    {
        new i = greenhouse_active[x];

        if(!IsPlayerInRangeOfPoint(playerid, 2.0,
            greenhouse[i][GH_X],
            greenhouse[i][GH_Y],
            greenhouse[i][GH_Z]))
            continue;

        new msg[64];
        format(msg,sizeof msg,
            "Рост: %d/%d",
            greenhouse[i][GH_STEP],
            GREENHOUSE_STEP_COUNT
        );

        SendClientMessage(playerid, -1, msg);
        return 1;
    }
    return 1;
}