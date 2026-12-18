export function ListingGridSkeleton({count=8}:{count?:number}) {
  return <div className="browse-grid listing-grid-skeleton" aria-label="Loading listings" aria-busy="true">
    {Array.from({length:count},(_,index)=><div className="listing-skeleton-card" key={index}><span/><div><i/><i/><i/></div></div>)}
  </div>;
}
