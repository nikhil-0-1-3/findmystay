import React from 'react';
import { api } from '../api';
import { Badge, Err, Table, useLoad, date } from '../ui.jsx';

export default function Visits() {
  const { data, error } = useLoad(() => api.get('/visits'));
  return (
    <>
      <h1>Visits</h1>
      <Err msg={error} />
      <Table rows={data} cols={[
        { h: 'Visit time', r: (v) => date(v.when) },
        { h: 'Listing', r: (v) => <b>{v.propertyTitle}</b> },
        { h: 'Requested by', r: (v) => v.seekerName },
        { h: 'Status', r: (v) => <Badge on={v.status === 'confirmed'} yes="Confirmed" no={v.status} /> },
      ]} />
    </>
  );
}
