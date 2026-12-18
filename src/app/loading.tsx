export default function Loading() {
  return <main className="page-shell route-loading" aria-label="Loading page" aria-busy="true">
    <div className="route-loading-heading"><span/><span/><span/></div>
    <div className="route-loading-grid">{Array.from({length:8},(_,index)=><div className="route-loading-card" key={index}><span/><div><i/><i/></div></div>)}</div>
  </main>;
}
